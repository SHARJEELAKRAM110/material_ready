import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ready/src/checker.dart';
import 'package:material_ready/src/pubspec_parser.dart';
import 'package:material_ready/src/tar_reader.dart';

List<int> entry(String path, String body, {String type = '0'}) {
  final data = utf8.encode(body);
  final h = Uint8List(512);
  h.setAll(0, ascii.encode(path));
  h.setAll(124, ascii.encode(data.length.toRadixString(8).padLeft(11, '0')));
  h.setAll(156, ascii.encode(type));
  h.setAll(257, ascii.encode('ustar'));
  return [...h, ...data, ...Uint8List((512 - data.length % 512) % 512)];
}

List<int> tar(List<List<int>> entries) => [
  for (final e in entries) ...e,
  ...Uint8List(1024),
];

/// A fake pub.dev with one package, `p`.
Checker fake(
  Map<String, String> files, {
  bool flutter = true,
  List<Map<String, Object?>> versions = const [],
  int status = 200,
  void Function()? onRequest,
}) => Checker(
  MockClient((request) async {
    onRequest?.call();
    if (status != 200) return http.Response('', status);
    if (request.url.path.startsWith('/api/packages/')) {
      return http.Response(
        jsonEncode({
          'latest': {
            'version': '2.0.0',
            'archive_url': 'https://pub.dev/a.tar.gz',
            'pubspec': {
              'dependencies': {
                if (flutter) 'flutter': {'sdk': 'flutter'},
              },
            },
          },
          'versions': versions,
        }),
        200,
      );
    }
    return http.Response.bytes(
      gzip.encode(tar([for (final f in files.entries) entry(f.key, f.value)])),
      200,
    );
  }),
);

void main() {
  group('parsePubspec', () {
    test('reads hosted packages and skips SDK ones', () {
      final deps = parsePubspec('''
name: app
dependencies:
  flutter:
    sdk: flutter
  dio: ^5.0.0
  any_version:
  long:
    version: ^1.0.0
    hosted: https://pub.dev
dev_dependencies:
  lints: ^6.0.0
''');
      expect(deps.map((d) => d.name), ['dio', 'any_version', 'long']);
      expect(deps.map((d) => d.constraint), ['^5.0.0', 'any', '^1.0.0']);
      expect(deps.every((d) => d.uncheckable == null), isTrue);
    });

    test('marks git, path and other servers as uncheckable', () {
      final deps = parsePubspec('''
dependencies:
  a: {git: https://example.com/a.git}
  b: {path: ../b}
  c: {hosted: https://example.com, version: ^1.0.0}
''');
      expect(deps.every((d) => d.uncheckable != null), isTrue);
    });

    test('explains bad input', () {
      for (final bad in [
        '',
        'just text',
        'name: app',
        'dependencies:\n  flutter:\n    sdk: flutter',
        'dependencies:\n  a: [\n',
        'dependencies:\n  ../evil: 1.0.0',
      ]) {
        expect(() => parsePubspec(bad), throwsFormatException, reason: bad);
      }
    });
  });

  group('readTar', () {
    final long = 'lib/${'x' * 120}.dart';
    final pax = ' path=$long\n';
    final bytes = tar([
      entry('lib/a.dart', 'A' * 700),
      entry('README.md', 'skip me'),
      entry('./lib/b.dart', 'B' * 512),
      entry('lib/empty.dart', ''),
      entry('pax', '${pax.length + 3}$pax', type: 'x'),
      entry('lib/short.dart', 'C'),
      entry('gnu', '$long\x00', type: 'L'),
      entry('lib/short.dart', 'D'),
    ]);

    // Chunk edges fall anywhere in a real download.
    for (final size in [1, 7, 511, 512, 513, 100000]) {
      test('gives the same files in chunks of $size', () async {
        final chunks = Stream.fromIterable([
          for (var i = 0; i < bytes.length; i += size)
            bytes.sublist(i, (i + size).clamp(0, bytes.length)),
        ]);
        final got = await readTar(
          chunks,
          (p) => p.startsWith('lib/'),
        ).map((e) => (e.$1, utf8.decode(e.$2))).toList();
        expect(got, [
          ('lib/a.dart', 'A' * 700),
          ('lib/b.dart', 'B' * 512),
          ('lib/empty.dart', ''),
          (long, 'C'),
          (long, 'D'),
        ]);
      });
    }

    test('rejects a cut-off archive', () {
      expect(
        readTar(Stream.value(bytes.sublist(0, 800)), (_) => true).toList(),
        throwsFormatException,
      );
    });
  });

  group('Checker', () {
    const p = Dependency('p', constraint: '^2.0.0');

    test('finds old imports in lib only, ignoring comments', () async {
      final r = await fake({
        'lib/a.dart': "import 'package:flutter/material.dart';",
        'lib/b.dart': 'export "package:flutter/cupertino.dart";',
        'lib/c.dart': "// import 'package:flutter/material.dart';",
        'example/lib/main.dart': "import 'package:flutter/material.dart';",
      }).check(p);
      expect(r.status, Status.notReady);
      expect(
        r.finding,
        '2 files import the old Material and Cupertino libraries',
      );
    });

    test('a half-migrated package is not ready', () async {
      final r = await fake({
        'lib/a.dart': "import 'package:material_ui/material_ui.dart';",
        'lib/b.dart': "import 'package:flutter/material.dart';",
      }).check(p);
      expect(r.status, Status.notReady);
    });

    test('tells moved from not affected', () async {
      final moved = await fake({
        'lib/a.dart': "import 'package:material_ui/material_ui.dart';",
      }).check(p);
      final none = await fake({
        'lib/a.dart': "import 'package:flutter/widgets.dart';",
      }).check(p);
      expect(moved.status, Status.moved);
      expect(none.status, Status.notAffected);
    });

    test('skips the download for pure Dart packages', () async {
      var requests = 0;
      final r = await fake(
        {},
        flutter: false,
        onRequest: () => requests++,
      ).check(p);
      expect(r.status, Status.notAffected);
      expect(requests, 1);
    });

    test('says when the pubspec blocks the checked version', () async {
      final c = fake({'lib/a.dart': ''});
      expect((await c.check(p)).blockedBy, isNull);
      final old = await c.check(const Dependency('p', constraint: '^1.0.0'));
      expect(old.blockedBy, '^1.0.0');
    });

    test('mentions a migrated pre-release', () async {
      final r = await fake(
        {'lib/a.dart': "import 'package:flutter/material.dart';"},
        versions: [
          {
            'version': '3.0.0-beta.1',
            'pubspec': {
              'dependencies': {'material_ui': '^1.0.0'},
            },
          },
        ],
      ).check(p);
      expect(r.preRelease, '3.0.0-beta.1');
    });

    test('reports failures as unknown and retries them', () async {
      var requests = 0;
      final c = fake({}, status: 500, onRequest: () => requests++);
      expect((await c.check(p)).status, Status.unknown);
      await c.check(p);
      expect(requests, 2);
      final missing = await fake({}, status: 404).check(p);
      expect(missing.reason, contains('find it'));
    });

    test('keeps pubspec order and reports progress', () async {
      final seen = <int>[];
      final report = await fake({'lib/a.dart': ''}).checkAll([
        for (var i = 0; i < 9; i++) Dependency('p$i'),
      ], onProgress: seen.add);
      expect(report.packages.map((r) => r.name), [
        for (var i = 0; i < 9; i++) 'p$i',
      ]);
      expect(seen, [1, 2, 3, 4, 5, 6, 7, 8, 9]);
    });
  });

  test('percent rounds, but never up to 100', () {
    Report of(int ready, int total) => Report([
      for (var i = 0; i < total; i++)
        PackageResult('$i', i < ready ? Status.moved : Status.notReady),
    ]);
    expect(of(11, 16).percent, 69);
    expect(of(299, 300).percent, 99);
    expect(of(3, 3).percent, 100);
    expect(of(0, 3).percent, 0);
  });
}
