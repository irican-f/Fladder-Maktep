import 'package:flutter_test/flutter_test.dart';

import '../../tools/build_tv.dart';

void main() {
  const html =
      '<html><head><base href="/"></head><body><script src="flutter_bootstrap.js" async></script></body></html>';

  test('the version drops the pubspec build number', () {
    expect(tvVersion('name: x\nversion: 0.12.1+7\n'), '0.12.1');
    expect(() => tvVersion('name: x\n'), throwsA(isA<TvBuildException>()));
  });

  test('webOS index loads tv.js before Flutter, from a relative base', () {
    expect(
      tvIndexHtml(html, tizen: false),
      '<html><head><base href="./"></head><body>'
      '<script src="tv.js"></script><script src="flutter_bootstrap.js" async></script></body></html>',
    );
  });

  test('Tizen index adds webapis.js and a transparent page for the AVPlay plane', () {
    final result = tvIndexHtml(html, tizen: true);
    expect(result, contains('<style>html,body{background:transparent}</style></head>'));
    expect(
      result,
      contains(
        r'<script src="$WEBAPIS/webapis/webapis.js"></script><script src="tv.js"></script>'
        '<script src="flutter_bootstrap.js"',
      ),
    );
  });

  test('both manifests get the pubspec version', () {
    expect(stampWebOsVersion('{"id": "a", "version": "0.0.0"}', '1.2.3'), '{"id": "a", "version": "1.2.3"}');
    expect(
      stampTizenVersion('<widget xmlns="w" id="http://x" version="0.0.0" viewmodes="maximized">', '1.2.3'),
      '<widget xmlns="w" id="http://x" version="1.2.3" viewmodes="maximized">',
    );
  });

  test('the TV config bundles no server, Seerr or JellyBot', () {
    expect(emptyTvConfig, isNot(contains('http')));
    expect(RegExp(r':\s*null').allMatches(emptyTvConfig).length, 6);
  });
}
