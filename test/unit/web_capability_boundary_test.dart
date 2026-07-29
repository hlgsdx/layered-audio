import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/app/default_media_import_web.dart' as web_import;
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/presentation/current_project_player_page.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  test('Web 能力明确保留基础 UI，并限制持久化媒体承诺', () {
    const capabilities = PlatformCapabilities.webExperimental;

    expect(capabilities.experimental, isTrue);
    expect(capabilities.localMediaPlayback, isTrue);
    expect(capabilities.sessionOnlyFilePlayback, isTrue);
    expect(capabilities.durableManagedImport, isFalse);
    expect(capabilities.restartRecovery, isFalse);
  });

  test('Web 导入器明确关闭持久化托管媒体导入', () {
    expect(web_import.webManagedMediaImportSupported, isFalse);
  });

  testWidgets('Web 页面启用当前会话导入并明确实验性限制', (tester) async {
    final track = ProjectTrack(
      id: ProjectTrackId.parse('track-web-capability'),
      projectId: ProjectId.parse('project-web-capability'),
      mediaAssetId: MediaAssetId.parse('asset-web-capability'),
      title: 'Web 实验轨道',
      order: 0,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    final project = MixProject(
      id: track.projectId,
      title: 'Web 能力项目',
      trackIds: <ProjectTrackId>[track.id],
      createdAt: track.createdAt,
      updatedAt: track.updatedAt,
      lastOpenedAt: track.updatedAt,
    );
    final session = MixSessionController(
      project: project,
      tracks: <ProjectTrack>[track],
      playerFactory: FakeTrackPlayerFactory(),
      capabilities: PlatformCapabilities.webExperimental,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CurrentProjectPlayerPage(
          session: session,
          project: project,
          tracks: <ProjectTrack>[track],
          capabilities: PlatformCapabilities.webExperimental,
          onImport: () async {},
        ),
      ),
    );

    expect(find.text('叠声'), findsOneWidget);
    expect(find.text('1 条轨道'), findsOneWidget);
    expect(find.text('Web 实验模式：本地播放仅限当前会话，不保证重启后恢复。'), findsOneWidget);
    final importButton = tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('导入音频'),
        matching: find.byWidgetPredicate(
          (widget) => widget is ButtonStyleButton,
        ),
      ),
    );
    expect(importButton.onPressed, isNotNull);
    expect(find.byType(Card), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });
}
