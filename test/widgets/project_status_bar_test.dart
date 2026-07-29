import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/project_status_bar.dart';

void main() {
  testWidgets(
    'renders supplied total and playing counts without a project title',
    (tester) async {
      await tester.pumpWidget(
        _app(const ProjectStatusBar(trackCount: 4, playingCount: 2)),
      );

      expect(find.text('4 条轨道'), findsOneWidget);
      expect(find.text('2 正在播放'), findsOneWidget);
      expect(find.text('深夜耳语'), findsNothing);
      final playing = tester.widget<Text>(find.text('2 正在播放'));
      expect(playing.style?.color, AppColors.primary);
    },
  );

  testWidgets('exposes count, import, and status-region semantics', (
    tester,
  ) async {
    final regions = <String>[];
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        ProjectStatusBar(
          trackCount: 4,
          playingCount: 2,
          onImport: _noopAsync,
          onBuildRegion: regions.add,
        ),
      ),
    );

    final trackCount = tester.getSemantics(find.text('4 条轨道'));
    expect(trackCount.value, '4');
    final playingCount = tester.getSemantics(find.text('2 正在播放'));
    expect(playingCount.value, '2');

    final import = tester.getSemantics(find.bySemanticsLabel('导入音频'));
    expect(import.flagsCollection.isButton, isTrue);
    expect(import.flagsCollection.isEnabled, isNotNull);
    expect(import.value, '可用');
    expect(regions, <String>['status']);
    semantics.dispose();
  });

  testWidgets('delegates the import action', (tester) async {
    var imports = 0;
    await tester.pumpWidget(
      _app(
        ProjectStatusBar(
          trackCount: 1,
          playingCount: 0,
          onImport: () {
            imports += 1;
          },
        ),
      ),
    );

    expect(find.bySemanticsLabel('导入音频'), findsOneWidget);
    await tester.tap(find.byKey(ProjectStatusBar.importButtonKey));
    expect(imports, 1);
  });

  testWidgets('keeps the Web disclosure outside the status bar', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const Column(
          children: <Widget>[
            ProjectStatusBar(trackCount: 1, playingCount: 0),
            ProjectCapabilityNotice(
              durableManagedImport: false,
              sessionOnlyFilePlayback: true,
            ),
          ],
        ),
      ),
    );

    expect(find.text('Web 实验模式：本地播放仅限当前会话，不保证重启后恢复。'), findsOneWidget);
  });

  testWidgets('reflows status and import action for enlarged text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2)),
        child: _app(const ProjectStatusBar(trackCount: 8, playingCount: 3)),
      ),
    );

    expect(tester.takeException(), isNull);
  });
}

Widget _app(Widget child) => MaterialApp(theme: AppTheme.dark(), home: child);

Future<void> _noopAsync() async {}
