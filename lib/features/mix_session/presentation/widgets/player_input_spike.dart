import 'package:flutter/material.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';

/// Neutral data-source harness for Section 1 input sufficiency checks.
///
/// It intentionally accepts the existing domain collection, session snapshot,
/// and media map directly. It is not an Application projection and does not
/// add or derive a filename field.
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
