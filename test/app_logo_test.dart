import 'package:amparo/core/theme/app_theme.dart';
import 'package:amparo/shared/widgets/app_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [24.0, 32.0, 54.0, 96.0]) {
    testWidgets('original shield fits width $width with large text', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: Center(
              child: SizedBox.square(dimension: width, child: const AppLogo()),
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.shield_outlined), findsOneWidget);
      expect(
        tester.getSize(find.byType(FittedBox)).width,
        lessThanOrEqualTo(width),
      );
      expect(tester.takeException(), isNull);
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('Logo do AMPARO'), findsOneWidget);
      semantics.dispose();
    });
  }
  testWidgets('store files and source images are not bundled assets', (
    tester,
  ) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();
    expect(assets, contains('assets/branding/amparo-mark.png'));
    expect(
      assets.where(
        (p) =>
            p.startsWith('docs/') ||
            p.startsWith('tool/') ||
            p.contains('amparo-source') ||
            p.contains('play-store'),
      ),
      isEmpty,
    );
  });
}
