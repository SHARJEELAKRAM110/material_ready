import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ready/main.dart';
import 'package:material_ready/src/checker.dart';
import 'package:material_ready/src/result_view.dart';
import 'package:material_ready/src/share_card.dart';
import 'package:material_ready/src/theme.dart';
import 'package:material_ui/material_ui.dart';

PackageResult pkg(String name, Status s) => PackageResult(
  name,
  s,
  version: '1.0.0',
  oldFiles: s == Status.notReady ? 2 : 0,
  usesOldMaterial: s == Status.notReady,
  reason: 'It comes from a Git repository, so we can’t read it.',
);

Report mixed(int n) => Report([
  for (var i = 0; i < n; i++)
    pkg('a_rather_long_package_name_$i', Status.values[i % 4]),
]);

void main() {
  // Tests have no network, so fall back to the test font.
  setUpAll(() => GoogleFonts.config.allowRuntimeFetching = false);

  Future<void> pump(WidgetTester t, Widget w, Size size) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(w);
    await t.pump();
  }

  for (final width in [360.0, 720.0, 1280.0]) {
    for (final n in [1, 4, 60]) {
      testWidgets('result fits $width px with $n packages', (t) async {
        await pump(
          t,
          MaterialApp(
            home: ResultView(report: mixed(n), onReset: () {}),
          ),
          Size(width, 900),
        );
        expect(t.takeException(), isNull);
      });
    }
  }

  testWidgets('explains an empty pubspec, then checks one', (t) async {
    final checker = Checker(MockClient((_) async => http.Response('', 404)));
    await pump(t, App(checker: checker), const Size(1280, 900));
    await t.tap(find.text('Check packages'));
    await t.pump();
    expect(find.text('Paste your pubspec.yaml first.'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'dependencies:\n  dio: ^5.0.0');
    await t.tap(find.text('Check packages'));
    await t.pumpAndSettle();
    expect(find.text('0%'), findsOneWidget);
    expect(find.textContaining('find it on pub.dev'), findsOneWidget);

    await t.tap(find.text('Check another pubspec'));
    await t.pumpAndSettle();
    expect(find.textContaining('dio: ^5.0.0'), findsOneWidget);
  });

  test('share card address is left out when running locally', () {
    expect(
      siteHost(Uri.parse('https://movedyet.netlify.app/#x')),
      'movedyet.netlify.app',
    );
    expect(siteHost(Uri.parse('http://localhost:5540/')), '');
    expect(siteHost(Uri.parse('https://localhost/')), '');
    expect(siteHost(Uri.parse('file:///app/')), '');
  });

  testWidgets('share card exports at 1200 × 627 on a phone', (t) async {
    final key = GlobalKey();
    await pump(
      t,
      MaterialApp(
        home: Center(
          child: FittedBox(
            child: RepaintBoundary(
              key: key,
              child: ShareCard(mixed(16), site: 'movedyet.netlify.app'),
            ),
          ),
        ),
      ),
      const Size(360, 800),
    );
    expect(t.takeException(), isNull);
    expect(find.text('Check yours: movedyet.netlify.app'), findsOneWidget);
    final png = (await t.runAsync(() => renderPng(key)))!;
    expect(png.getUint32(16, Endian.big), 1200);
    expect(png.getUint32(20, Endian.big), 627);
  });
}
