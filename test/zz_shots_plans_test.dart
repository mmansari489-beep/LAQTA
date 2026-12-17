import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:laqta/core/l10n/app_strings.dart';
import 'package:laqta/core/theme/app_theme.dart';
import 'package:laqta/features/plans/plans_page.dart';
import 'package:laqta/services/app_services.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

Future<void> _loadFonts() async {
  final cairo = File('assets/fonts/Cairo.ttf').readAsBytesSync();
  await (FontLoader(
        'Cairo',
      )..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(cairo)))))
      .load();
  const iconPath =
      '/home/box/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final icons = File(iconPath).readAsBytesSync();
  await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(ByteData.sublistView(Uint8List.fromList(icons)))))
      .load();
}

Future<void> _pumpPlans(WidgetTester tester, {required bool yearly}) async {
  await _loadFonts();
  const logical = Size(393, 2900);
  tester.view.devicePixelRatio = 2.0;
  tester.view.physicalSize = Size(logical.width * 2, logical.height * 2);
  tester.view.padding = const FakeViewPadding(top: 94, bottom: 48);
  addTearDown(tester.view.reset);

  final (services, _) = await testServices();
  await tester.pumpWidget(
    RepaintBoundary(
      key: const Key('shot'),
      child: AppScope(
        services: services,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          locale: const Locale('ar', 'SA'),
          theme: AppTheme.light,
          builder: (context, child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Scaffold(
            backgroundColor: const Color(0xFFF3F5FA),
            body: PlansPage(initialYearly: yearly),
          ),
        ),
      ),
    ),
  );
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Future<void> _saveShot(WidgetTester tester, String path) async {
  final boundary = tester.renderObject(
    find.byKey(const Key('shot')),
  ) as RenderRepaintBoundary;
  final image = await boundary.toImage(pixelRatio: 2.0);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final out = File(path);
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(bytes!.buffer.asUint8List());
  // ignore: avoid_print
  print('wrote $path ${out.lengthSync()} bytes ${image.width}x${image.height}');
}

void main() {
  final enabled = Platform.environment['LAQTA_SHOTS'] == '1';
  final mode = Platform.environment['LAQTA_SHOT_MODE'] ?? 'all';

  testWidgets('render monthly plans screenshot', (tester) async {
    await _pumpPlans(tester, yearly: false);
    expect(find.text(AppStrings.business), findsOneWidget);
    expect(find.text('19'), findsOneWidget);
    expect(find.text(AppStrings.topUpOffer), findsOneWidget);
    await _saveShot(tester, '/workspace/laqta-shots-navy/05-plans.png');
  }, skip: !enabled || (mode != 'all' && mode != 'monthly'));

  testWidgets('render yearly plans screenshot', (tester) async {
    await _pumpPlans(tester, yearly: true);
    expect(find.text(AppStrings.business), findsOneWidget);
    expect(find.text('190'), findsOneWidget);
    expect(find.text('990'), findsOneWidget);
    expect(find.text(AppStrings.topUpOffer), findsOneWidget);
    await _saveShot(tester, '/workspace/laqta-shots-navy/05-plans-yearly.png');
  }, skip: !enabled || (mode != 'all' && mode != 'yearly'));
}
