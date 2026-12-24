// Looks into what a build produced and fails when it names our server, which users type, or JellyBot: the plugin gives it
// to signed-in users, no package may. Run by release_manager.dart and build_tv.dart after each build, and by hand:
//
//   fvm dart run tools/package_secrets.dart <folder, apk, ipa, wgt, ipk...>...

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

const _addresses = {'baseUrl', 'jellybotBaseUrl'};
const _keys = {'jellybotAccessToken', 'jellybotAccessTokenId', ..._addresses};
const _localConfig = 'config.local.json';

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('Usage: dart run tools/package_secrets.dart <package>...');
    exit(64);
  }
  exit(checkPackages(args) ? 0 : 1);
}

/// Says what was found in [packages], and whether they are clean.
bool checkPackages(Iterable<String> packages) {
  final secrets = localSecrets(File(p.join('config', _localConfig)));
  if (secrets.isEmpty) {
    stderr.writeln(
      'WARNING: no tokens in config/$_localConfig on this machine. Only names and keys are looked for: a token compiled '
      'in would not be seen.',
    );
  }
  var clean = true;
  for (final package in packages) {
    List<String> problems;
    try {
      problems = packageSecrets(package, secrets: secrets);
    } on FileSystemException catch (e) {
      problems = ['$package could not be looked into: ${e.message}'];
    }
    for (final problem in problems) {
      stderr.writeln('NOT TO BE PUBLISHED: $problem');
    }
    if (problems.isEmpty) {
      stdout.writeln('$package names neither our server nor JellyBot');
    }
    clean = clean && problems.isEmpty;
  }
  return clean;
}

/// The tokens this machine develops with, by key: they must not have been compiled in either.
Map<String, String> localSecrets(File local) {
  if (!local.existsSync()) return const {};
  final json = jsonDecode(local.readAsStringSync()) as Map<String, dynamic>;
  return {
    for (final key in _keys)
      if (!_addresses.contains(key))
        if (json[key] case final String value when value.isNotEmpty) key: value,
  };
}

/// What must not be in the folder or file at [path], archives opened. Names files and keys, never a value. Throws when
/// there is nothing to look into.
List<String> packageSecrets(String path, {Map<String, String> secrets = const {}}) {
  final files = FileSystemEntity.isDirectorySync(path)
      ? Directory(path).listSync(recursive: true).whereType<File>().toList()
      : [File(path)];
  if (files.isEmpty) {
    throw FileSystemException('Nothing to look into', path);
  }
  final needles = {
    for (final MapEntry(:key, :value) in secrets.entries) ...{
      key: latin1.encode(value),
      '$key (UTF-16)': Uint8List.fromList([
        for (final unit in value.codeUnits) ...[unit & 255, unit >> 8],
      ]),
    },
  };
  return [for (final file in files) ..._look(file.path, file.readAsBytesSync(), needles)];
}

Iterable<String> _look(String name, Uint8List bytes, Map<String, Uint8List> needles) sync* {
  if (name.endsWith(_localConfig)) {
    yield '$name is there';
  }
  if (name.endsWith('.json')) {
    for (final key in _filledKeys(bytes)) {
      yield '$name gives a value to $key';
    }
  }
  for (final MapEntry(:key, value: needle) in needles.entries) {
    if (_contains(bytes, needle)) {
      yield "$name holds this machine's $key";
    }
  }
  for (final file in _open(name, bytes)) {
    if (file.isFile) {
      yield* _look('$name > ${file.name}', file.content, needles);
    }
  }
}

Iterable<String> _filledKeys(Uint8List bytes) {
  final found = <String>{};
  void walk(Object? json) {
    if (json is Map) {
      for (final MapEntry(:key, :value) in json.entries) {
        if (_keys.contains(key) && value != null && value != '') found.add('$key');
        walk(value);
      }
    } else if (json is List) {
      json.forEach(walk);
    }
  }

  try {
    walk(jsonDecode(utf8.decode(bytes)));
  } on FormatException {
    // Not JSON after all: the values are still looked for above.
  }
  return found;
}

/// The files of a zip (apk, ipa, wgt...), a tar.gz or a webOS ipk; nothing for anything else.
Iterable<ArchiveFile> _open(String name, Uint8List bytes) {
  bool starts(List<int> magic) => bytes.length > magic.length && _matches(bytes, magic, 0);
  if (starts(const [0x50, 0x4b, 3, 4])) return ZipDecoder().decodeBytes(bytes).files;
  if (starts(const [0x1f, 0x8b])) {
    final content = const GZipDecoder().decodeBytes(bytes);
    return p.extension(p.withoutExtension(name)) == '.tar' ? TarDecoder().decodeBytes(content).files : const [];
  }
  return starts(ascii.encode('!<arch>\n')) ? _ar(bytes) : const [];
}

/// An ipk is an `ar`: a header of 60 characters (name, dates, size at 48) before each file, on even offsets.
Iterable<ArchiveFile> _ar(Uint8List bytes) sync* {
  for (var at = 8; at + 60 <= bytes.length;) {
    final header = latin1.decode(Uint8List.sublistView(bytes, at, at + 60));
    final size = int.parse(header.substring(48, 58).trim());
    final name = header.substring(0, 16).trim().replaceFirst(RegExp(r'/$'), '');
    yield ArchiveFile.bytes(name, Uint8List.sublistView(bytes, at + 60, at + 60 + size));
    at += 60 + size + size % 2;
  }
}

bool _contains(Uint8List bytes, Uint8List needle) {
  final last = bytes.length - needle.length;
  for (var at = bytes.indexOf(needle.first); at >= 0 && at <= last; at = bytes.indexOf(needle.first, at + 1)) {
    if (_matches(bytes, needle, at)) return true;
  }
  return false;
}

bool _matches(Uint8List bytes, List<int> needle, int at) {
  for (var i = 0; i < needle.length; i++) {
    if (bytes[at + i] != needle[i]) return false;
  }
  return true;
}
