// Builds the web app and packages it for LG webOS (.ipk) and Samsung Tizen (.wgt) into build/tv (--out-dir).
// The version comes from pubspec.yaml; tv/ holds the templates (version 0.0.0 is replaced at build time).
// Needs: fvm, the ares CLI (npm i -g @webos-tools/cli) and the Tizen Studio CLI with an active security profile,
// both on PATH.
//
//   dart run tools/build_tv.dart [--skip-build] [--tizen-profile samsung] [--web-dir build/web] [--out-dir build/tv]

import 'dart:io';

import 'package:args/args.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;

/// TV packages bundle no server, Seerr or JellyBot: the user sets them in the app, which also lets the same package
/// go to the stores.
const emptyTvConfig =
    '{"baseUrl":null,"seerrBaseUrl":null,"seerrHeader":null,"jellybotBaseUrl":null,'
    '"jellybotAccessTokenId":null,"jellybotAccessToken":null}';

class TvBuildException implements Exception {
  final String message;
  const TvBuildException(this.message);

  @override
  String toString() => message;
}

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addFlag('skip-build', negatable: false, help: 'Package the existing web build without rebuilding it.')
    ..addOption('tizen-profile', defaultsTo: 'samsung', help: 'Tizen security profile used to sign the .wgt.')
    ..addOption('web-dir', defaultsTo: p.join('build', 'web'), help: 'Flutter web output folder.')
    ..addOption('out-dir', defaultsTo: p.join('build', 'tv'), help: 'Where the packages are written.')
    ..addFlag('help', abbr: 'h', negatable: false);
  final ArgResults parsed;
  try {
    parsed = parser.parse(args);
  } on FormatException catch (e) {
    stderr.writeln('${e.message}\n${parser.usage}');
    exit(64);
  }
  if (parsed['help'] as bool) {
    stdout.writeln('Usage: dart run tools/build_tv.dart [options]\n${parser.usage}');
    return;
  }
  try {
    await buildTv(
      root: Directory.current.path,
      skipBuild: parsed['skip-build'] as bool,
      tizenProfile: parsed['tizen-profile'] as String,
      webDir: parsed['web-dir'] as String,
      outDir: parsed['out-dir'] as String,
    );
  } on TvBuildException catch (e) {
    stderr.writeln(e);
    exit(1);
  }
}

Future<void> buildTv({
  required String root,
  bool skipBuild = false,
  String tizenProfile = 'samsung',
  String webDir = 'build/web',
  String outDir = 'build/tv',
}) async {
  final web = p.join(root, webDir);
  final out = p.join(root, outDir);
  final version = tvVersion(File(p.join(root, 'pubspec.yaml')).readAsStringSync());

  if (!skipBuild) {
    await _run('fvm', ['flutter', 'build', 'web', '--release', '--no-web-resources-cdn', '-o', web], root);
  }

  // Throws when the folder is locked (e.g. the webOS Simulator running it): a leftover would nest the build inside.
  final outFolder = Directory(out);
  if (outFolder.existsSync()) {
    outFolder.deleteSync(recursive: true);
  }

  for (final target in ['webos', 'tizen']) {
    final app = p.join(out, target);
    _copyFolder(Directory(web), Directory(app));
    final index = File(p.join(app, 'index.html'));
    index.writeAsStringSync(tvIndexHtml(index.readAsStringSync(), tizen: target == 'tizen'));
    File(p.join(root, 'tv', 'tv.js')).copySync(p.join(app, 'tv.js'));
    _copyFolder(Directory(p.join(root, 'tv', target)), Directory(app));
    final config = Directory(p.join(app, 'assets', 'config'))..createSync(recursive: true);
    final local = File(p.join(config.path, 'config.local.json'));
    if (local.existsSync()) {
      local.deleteSync();
    }
    File(p.join(config.path, 'config.json')).writeAsStringSync(emptyTvConfig);
  }

  final appinfo = File(p.join(out, 'webos', 'appinfo.json'));
  appinfo.writeAsStringSync(stampWebOsVersion(appinfo.readAsStringSync(), version));
  final configXml = File(p.join(out, 'tizen', 'config.xml'));
  configXml.writeAsStringSync(stampTizenVersion(configXml.readAsStringSync(), version));

  // webOS wants an 80x80 icon and a 130x130 largeIcon; resized from the 512 so they follow it.
  final source = img.decodePng(File(p.join(web, 'icons', 'Icon-512.png')).readAsBytesSync());
  if (source == null) {
    throw const TvBuildException('icons/Icon-512.png is not a readable PNG');
  }
  for (final (name, size) in [('icon.png', 80), ('largeIcon.png', 130)]) {
    final resized = img.copyResize(source, width: size, height: size, interpolation: img.Interpolation.cubic);
    File(p.join(out, 'webos', name)).writeAsBytesSync(img.encodePng(resized));
  }

  await _run('ares-package', [p.join(out, 'webos'), '-o', out], root);
  await _run('tizen', ['package', '-t', 'wgt', '-s', tizenProfile, '--', p.join(out, 'tizen')], root);
  // tizen install fails on file names with spaces, and the package is named after the app ("Cine Maktep.wgt").
  final wgt = Directory(p.join(out, 'tizen')).listSync().whereType<File>().firstWhere(
    (f) => f.path.endsWith('.wgt'),
    orElse: () => throw const TvBuildException('tizen package produced no .wgt'),
  );
  wgt.renameSync(p.join(out, 'CineMaktep.wgt'));

  for (final file in outFolder.listSync().whereType<File>()) {
    stdout.writeln('${p.basename(file.path)}  ${file.lengthSync()} bytes');
  }
}

/// X.Y.Z from pubspec.yaml: both stores want it without the build number.
String tvVersion(String pubspec) {
  final match = RegExp(r'^version:\s*(\d+\.\d+\.\d+)', multiLine: true).firstMatch(pubspec);
  if (match == null) {
    throw const TvBuildException('No X.Y.Z version in pubspec.yaml');
  }
  return match.group(1)!;
}

/// Packaged apps load from file://, so the base must be relative; tv.js maps the remote. On Tizen, AVPlay comes from
/// webapis.js and draws on a plane behind the page, so the page must be transparent.
String tvIndexHtml(String html, {required bool tizen}) {
  var result = html.replaceAll('<base href="/">', '<base href="./">');
  var scripts = '<script src="tv.js"></script>';
  if (tizen) {
    scripts = '<script src="\$WEBAPIS/webapis/webapis.js"></script>$scripts';
    result = result.replaceFirst('</head>', '<style>html,body{background:transparent}</style></head>');
  }
  return result.replaceFirst('<script src="flutter_bootstrap.js"', '$scripts<script src="flutter_bootstrap.js"');
}

String stampWebOsVersion(String appinfo, String version) =>
    appinfo.replaceFirst(RegExp(r'"version":\s*"[^"]*"'), '"version": "$version"');

String stampTizenVersion(String configXml, String version) =>
    configXml.replaceFirstMapped(RegExp(r'(<widget[^>]*\sversion=")[^"]*'), (m) => '${m.group(1)}$version');

void _copyFolder(Directory from, Directory to) {
  if (!from.existsSync()) {
    throw TvBuildException('Missing folder: ${from.path}');
  }
  to.createSync(recursive: true);
  for (final entity in from.listSync(recursive: true)) {
    final target = p.join(to.path, p.relative(entity.path, from: from.path));
    if (entity is Directory) {
      Directory(target).createSync(recursive: true);
    } else if (entity is File) {
      Directory(p.dirname(target)).createSync(recursive: true);
      entity.copySync(target);
    }
  }
}

/// runInShell finds .bat/.cmd wrappers (tizen.bat, ares-package.cmd) on Windows and plain binaries elsewhere.
Future<void> _run(String executable, List<String> args, String cwd) async {
  stdout.writeln('+ $executable ${args.join(' ')}');
  final process = await Process.start(
    executable,
    args,
    workingDirectory: cwd,
    mode: ProcessStartMode.inheritStdio,
    runInShell: true,
  );
  final code = await process.exitCode;
  if (code != 0) {
    throw TvBuildException('$executable failed (exit $code)');
  }
}
