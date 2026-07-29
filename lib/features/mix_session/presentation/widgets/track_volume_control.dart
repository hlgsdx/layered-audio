import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// Independent mute and saved-track-volume region.
///
/// The percentage intentionally reflects [TrackControllerState.trackVolume],
/// not the effective player output. Master-volume composition remains outside
/// the presentation layer.
final class TrackVolumeControl extends StatefulWidget {
  const TrackVolumeControl({
    required this.session,
    required this.trackId,
    super.key,
  });

  final MixSessionController session;
  final ProjectTrackId trackId;

  @override
  State<TrackVolumeControl> createState() => _TrackVolumeControlState();
}

final class _TrackVolumeControlState extends State<TrackVolumeControl> {
  late TrackControllerState _state;
  StreamSubscription<TrackControllerState>? _subscription;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant TrackVolumeControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.trackId != widget.trackId) {
      _disconnect();
      _connect();
    }
  }

  void _connect() {
    _state = widget.session.trackState(widget.trackId);
    _subscription = widget.session.trackStates(widget.trackId).listen((next) {
      if (_state.trackVolume != next.trackVolume ||
          _state.muted != next.muted) {
        if (mounted) {
          setState(() => _state = next);
        } else {
          _state = next;
        }
      } else {
        _state = next;
      }
    });
  }

  void _disconnect() {
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  @override
  void dispose() {
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = _state.muted;
    final volume = _state.trackVolume.value;
    final percent = (volume * 100).round();
    final tokens =
        Theme.of(context).extension<PlayerThemeExtension>() ??
        const PlayerThemeExtension.dark();
    final muteLabel = muted ? '取消静音' : '静音';

    return Row(
      children: <Widget>[
        SizedBox(
          width: AppSpacing.minimumInteractiveDimension,
          height: AppSpacing.minimumInteractiveDimension,
          child: Semantics(
            button: true,
            label: muteLabel,
            child: IconButton(
              key: ValueKey<String>('track-mute-${widget.trackId.value}'),
              tooltip: muteLabel,
              onPressed: () => unawaited(
                widget.session.setTrackMuted(widget.trackId, !muted),
              ),
              icon: Icon(muted ? Icons.volume_off : Icons.volume_up),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.xSmall),
        Expanded(
          child: Semantics(
            label: '轨道音量',
            value: '$percent%',
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
                activeTrackColor: tokens.sliderActive,
                inactiveTrackColor: tokens.sliderInactive,
              ),
              child: Slider(
                key: ValueKey<String>('track-volume-${widget.trackId.value}'),
                min: 0,
                max: 1,
                value: volume,
                semanticFormatterCallback: (value) =>
                    '轨道音量 ${(value * 100).round()}%',
                onChanged: (value) => unawaited(
                  widget.session.setTrackVolume(widget.trackId, Volume(value)),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.small),
        SizedBox(
          width: 42,
          child: Text(
            '$percent%',
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
