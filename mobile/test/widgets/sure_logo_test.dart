import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sure_mobile/theme/sure_theme.dart';
import 'package:sure_mobile/widgets/sure_logo.dart';

void main() {
  testWidgets('uses the launcher artwork for the active theme', (tester) async {
    for (final (theme, asset) in [
      (SureTheme.light, 'assets/icon/app_icon.png'),
      (SureTheme.dark, 'assets/icon/app_icon_dark.png'),
    ]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
          home: const Scaffold(body: Center(child: SureLogo(size: 40))),
        ),
      );

      final logo = tester.widget<Image>(find.byType(Image));
      final image = logo.image as ResizeImage;
      expect((image.imageProvider as AssetImage).assetName, asset);
      expect(logo.semanticLabel, 'For Sure');
      expect(logo.width, 40);
      expect(logo.height, 40);
    }
  });
}
