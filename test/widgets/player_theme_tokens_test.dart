import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/app/theme/app_typography.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';

void main() {
  test('dark player theme centralizes the approved baseline tokens', () {
    final theme = AppTheme.dark();
    final player = theme.extension<PlayerThemeExtension>();

    expect(theme.brightness, Brightness.dark);
    expect(theme.scaffoldBackgroundColor, AppColors.background);
    expect(theme.colorScheme.primary, AppColors.primary);
    expect(theme.colorScheme.error, AppColors.danger);
    expect(theme.textTheme.bodyMedium!.color, AppColors.textSecondary);
    expect(AppTypography.timeLabel.fontFeatures, AppTypography.tabularFigures);
    expect(AppSpacing.pageHorizontal, 16);

    expect(player, isNotNull);
    expect(player!.surfaceBorder, AppColors.surfaceBorder);
    expect(player.sliderActive, AppColors.primary);
    expect(player.badgeColors, <Color>[
      AppColors.primary,
      const Color(0xFFD77A9A),
      const Color(0xFF72B8D9),
      const Color(0xFF65B9A7),
    ]);
  });

  testWidgets('dark theme preserves Material button and slider semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark(),
        home: Scaffold(
          body: Column(
            children: <Widget>[
              FilledButton(
                key: const ValueKey<String>('theme-test-button'),
                onPressed: () {},
                child: const Text('播放'),
              ),
              Slider(
                key: const ValueKey<String>('theme-test-slider'),
                value: 0.5,
                onChanged: (_) {},
              ),
            ],
          ),
        ),
      ),
    );

    final theme = Theme.of(tester.element(find.byType(Scaffold)));
    expect(theme.colorScheme.brightness, Brightness.dark);
    expect(theme.sliderTheme.activeTrackColor, AppColors.primary);
    expect(
      tester
          .getSize(find.byKey(const ValueKey<String>('theme-test-button')))
          .height,
      greaterThanOrEqualTo(AppSpacing.minimumInteractiveDimension),
    );
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey<String>('theme-test-button')))
          .flagsCollection
          .isButton,
      isTrue,
    );
    expect(
      tester
          .getSemantics(find.byKey(const ValueKey<String>('theme-test-slider')))
          .flagsCollection
          .isSlider,
      isTrue,
    );
    semantics.dispose();
  });
}
