// Draws every screen in both designs at 1360×860 and 1280×720 and fails if
// anything overflows (the yellow-and-black stripes).

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hopper_recovery/main.dart';
import 'package:hopper_recovery/screens/settings_dialog.dart';

import 'screen_catalog.dart';

Future<void> _loadFonts() async {
  // The real fonts, so text takes up the space it really does.
  for (final (family, file) in const [
    ('Inter', 'Inter.ttf'),
    ('SpaceGrotesk', 'SpaceGrotesk.ttf'),
    ('JetBrainsMono', 'JetBrainsMono.ttf'),
  ]) {
    final loader = FontLoader(family)
      ..addFont(rootBundle.load('assets/fonts/$file'));
    await loader.load();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(_loadFonts);

  const sizes = [Size(1360, 860), Size(1280, 720)];
  for (final design in const ['classic', 'pro']) {
    for (final size in sizes) {
      group('$design ${size.width.toInt()}×${size.height.toInt()}', () {
        for (final name in scenarios) {
          testWidgets(name, (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await tester.pumpWidget(await scenarioApp(name, design));
            await tester.pump(const Duration(milliseconds: 500));
            await tester.pump(const Duration(milliseconds: 500));
            expect(tester.takeException(), isNull);
          });
        }
      });
    }
  }

  // Settings, with the Design picker on the first page, in both designs.
  for (final design in const ['classic', 'pro']) {
    for (final size in sizes) {
      testWidgets('$design ${size.width.toInt()}×${size.height.toInt()} settings', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(await scenarioApp('waiting', design));
        await tester.pump();
        unawaitedDialog(showSettings(tester.element(find.byType(Shell))));
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(milliseconds: 500));
        expect(find.text('Design'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  // Classic also comes in dark: check the start and done screens there too.
  for (final name in const ['waiting', 'done']) {
    testWidgets('classic dark 1280×720 $name', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(await scenarioApp(name, 'classic', dark: true));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  }
}

void unawaitedDialog(Future<void> f) {}
