import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_header.dart';

void main() {
  testWidgets('uses fixed product title and the supplied project title', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const PlayerHeader(projectTitle: '深夜耳语', onMenuPressed: _noop)),
    );

    expect(find.text('叠声'), findsOneWidget);
    expect(find.text('深夜耳语'), findsOneWidget);
    expect(find.byTooltip('深夜耳语'), findsOneWidget);
    expect(find.text('多音轨播放器'), findsNothing);
  });

  testWidgets('settings is visible, semantic, and delegated when supplied', (
    tester,
  ) async {
    var settingsCalls = 0;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        PlayerHeader(
          projectTitle: '多音轨播放器',
          onMenuPressed: _noop,
          onSettingsPressed: () => settingsCalls += 1,
        ),
      ),
    );

    expect(find.byKey(PlayerHeader.settingsButtonKey), findsOneWidget);
    expect(find.bySemanticsLabel('设置'), findsOneWidget);
    final settingsSemantics = tester.getSemantics(find.bySemanticsLabel('设置'));
    expect(settingsSemantics.flagsCollection.isButton, isTrue);
    expect(settingsSemantics.flagsCollection.isEnabled, isNotNull);
    await tester.tap(find.byKey(PlayerHeader.settingsButtonKey));
    expect(settingsCalls, 1);
    semantics.dispose();
  });

  testWidgets(
    'exposes menu and complete title semantics in the header region',
    (tester) async {
      final regions = <String>[];
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          PlayerHeader(
            projectTitle: '深夜耳语',
            onMenuPressed: _noop,
            onBuildRegion: regions.add,
          ),
        ),
      );

      final menuSemantics = tester.getSemantics(find.bySemanticsLabel('项目操作'));
      expect(menuSemantics.flagsCollection.isButton, isTrue);
      expect(menuSemantics.flagsCollection.isEnabled, isNotNull);

      expect(find.bySemanticsLabel('当前项目：深夜耳语'), findsOneWidget);
      expect(regions, <String>['header']);
      semantics.dispose();
    },
  );

  testWidgets('settings has neither layout content nor semantics when absent', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const PlayerHeader(projectTitle: '多音轨播放器', onMenuPressed: _noop)),
    );

    expect(find.byKey(PlayerHeader.settingsButtonKey), findsNothing);
    expect(find.bySemanticsLabel('设置'), findsNothing);
    semantics.dispose();
  });

  testWidgets('long project title remains one line without trailing overlap', (
    tester,
  ) async {
    const longTitle = '一段非常非常非常长的项目名称，用于验证紧凑页眉在窄屏上仍然保持单行省略显示';
    await tester.pumpWidget(
      _sizedApp(
        width: 320,
        child: const PlayerHeader(
          projectTitle: longTitle,
          onMenuPressed: _noop,
          onSettingsPressed: _noop,
        ),
      ),
    );

    final subtitle = tester.widget<Text>(find.byKey(PlayerHeader.subtitleKey));
    expect(subtitle.maxLines, 1);
    expect(subtitle.overflow, TextOverflow.ellipsis);
    final subtitleRect = tester.getRect(find.byKey(PlayerHeader.subtitleKey));
    final settingsRect = tester.getRect(
      find.byKey(PlayerHeader.settingsButtonKey),
    );
    expect(subtitleRect.right, lessThanOrEqualTo(settingsRect.left));
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}

Widget _app(Widget child) => MaterialApp(theme: AppTheme.dark(), home: child);

Widget _sizedApp({required double width, required Widget child}) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: Center(
      child: SizedBox(width: width, height: 100, child: child),
    ),
  );
}
