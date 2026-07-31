import 'package:flutter/material.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';

/// 用于第一阶段输入充分性检查的中性数据源验证组件。
///
/// 它直接接收现有领域集合、会话快照和媒体映射，不承担应用层投影职责，
/// 也不会新增或推导文件名字段。
final class PlayerInputSpike extends StatelessWidget {
  const PlayerInputSpike({
    required this.tracks,
    required this.sessionState,
    required this.assets,
    super.key,
  });

  final List<ProjectTrack> tracks;
  final MixSessionState sessionState;
  final Map<MediaAssetId, MediaAsset> assets;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey<String>('input-spike-column'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '${tracks.length}',
          key: const ValueKey<String>('input-spike-total-count'),
        ),
        Text(
          '${sessionState.playingCount}',
          key: const ValueKey<String>('input-spike-playing-count'),
        ),
        for (final track in tracks)
          Text(
            assets[track.mediaAssetId]?.originalName ?? '媒体资产缺失',
            key: ValueKey<String>('input-spike-filename-${track.id.value}'),
          ),
      ],
    );
  }
}
