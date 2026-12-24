import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import '../../tools/package_secrets.dart';
import '../../tools/release_manager.dart' show skipBuildRefusal;

const _made = 'made-up-token-7f3a';

void main() {
  late Directory folder;
  setUp(() => folder = Directory.systemTemp.createTempSync('package_secrets_test'));
  tearDown(() => folder.deleteSync(recursive: true));

  void write(String path, List<int> bytes) => File(p.join(folder.path, path))
    ..createSync(recursive: true)
    ..writeAsBytesSync(bytes);
  List<String> found([Map<String, String> secrets = const {}]) => packageSecrets(folder.path, secrets: secrets);

  test('a clean package passes, with the keys there and empty', () {
    write(
      'assets/config/config.json',
      utf8.encode('{"baseUrl":"https://x","jellybotAccessToken":null,"jellybotAccessTokenId":""}'),
    );
    write('main.dart.js', utf8.encode('jellybotAccessToken'));
    expect(found({'jellybotAccessToken': _made}), isEmpty);
  });

  for (final key in ['jellybotAccessToken', 'jellybotAccessTokenId', 'jellybotBaseUrl']) {
    test('$key with a value, in any json, is found and its value not repeated', () {
      write('assets/other.json', utf8.encode('{"a":[{"$key":"$_made"}]}'));
      expect(found().single, allOf(contains(key), contains('other.json'), isNot(contains(_made))));
    });
  }

  test('config.local.json is found, whatever is in it', () {
    write('assets/config/config.local.json', utf8.encode('{}'));
    expect(found().single, contains('config.local.json'));
  });

  test('a value of this machine compiled into the code is found, plain or as UTF-16', () {
    write('libapp.so', [0, 255, 1, ...latin1.encode(_made), 0]);
    write('data/app.so', [
      0,
      for (final unit in _made.codeUnits) ...[unit, 0],
    ]);
    final problems = found({'jellybotAccessToken': _made});
    expect(problems, hasLength(2));
    expect(problems.join(), isNot(contains(_made)));
  });

  test('an APK, a zip inside a zip, and a webOS package are opened', () {
    List<int> zip(String name, List<int> bytes) => ZipEncoder().encode(Archive()..add(ArchiveFile.bytes(name, bytes)));
    final config = utf8.encode('{"jellybotAccessToken":"$_made"}');
    write('app.apk', zip('assets/flutter_assets/config/config.json', config));
    write('bundle.ipa', zip('inner.zip', zip('config.local.json', utf8.encode('{}'))));
    final tar = const GZipEncoder().encode(
      TarEncoder().encode(Archive()..add(ArchiveFile.bytes('usr/config.json', config))),
    );
    final header = '${'data.tar.gz/'.padRight(48)}${'${tar.length}'.padRight(10)}`\n';
    write('tv.ipk', [...ascii.encode('!<arch>\n'), ...ascii.encode(header), ...tar]);
    expect(found(), hasLength(3));
  });

  test('nothing to look into is a failure, not a pass', () {
    expect(() => packageSecrets(p.join(folder.path, 'missing')), throwsA(isA<FileSystemException>()));
    expect(() => packageSecrets(folder.path), throwsA(isA<FileSystemException>()));
  });

  test('the secrets of this machine are read from the local file, tokens only', () {
    final local = File(p.join(folder.path, 'config.local.json'))
      ..writeAsStringSync('{"baseUrl":"https://x","jellybotAccessTokenId":"","jellybotAccessToken":"$_made"}');
    expect(localSecrets(local), {'jellybotAccessToken': _made});
    expect(localSecrets(File(p.join(folder.path, 'none.json'))), isEmpty);
  });

  test('a package that is not there is not a clean one', () {
    expect(checkPackages(['${folder.path}/missing']), isFalse);
    expect(checkPackages([folder.path]), isFalse, reason: 'an empty folder');
  });

  test('an installer or an image of an earlier build is not published', () {
    expect(skipBuildRefusal({'android', 'tv'}), isNull);
    expect(skipBuildRefusal({'android', 'web'}), contains('web'));
    expect(skipBuildRefusal({'windows'}), contains('windows'));
  });
}
