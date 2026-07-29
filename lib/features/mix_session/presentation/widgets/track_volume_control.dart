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
    this.samplePeriod = const Duration(milliseconds: 250),
    this.onBuildRegion,
    super.key,
  }) : assert(samplePeriod >= const Duration(milliseconds: 200)),
       assert(samplePeriod <= const Duration(milliseconds: 500));

  final MixSessionController session;
  final ProjectTrackId trackId;
  final Duration samplePeriod;
  final void Function(String region)? onBuildRegion;

  @override
  State<TrackVolumeControl> createState() => _TrackVolumeControlState();
}

final class _TrackVolumeControlState extends State<TrackVolumeControl> {
  late _VolumePresentation _presentation;
  _VolumePresentation? _latestPresentation;
  StreamSubscription<TrackControllerState>? _subscription;
  Timer? _sampleTimer;
  var _connectionEpoch = 0;
  var _disposed = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant TrackVolumeControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.trackId != widget.trackId ||
        oldWidget.samplePeriod != widget.samplePeriod) {
      _disconnect();
      _connect();
    }
  }

  void _connect() {
    final connectionEpoch = ++_connectionEpoch;
    _validateSamplePeriod(widget.samplePeriod);
    _presentation = _VolumePresentation.fromState(
      widget.session.trackState(widget.trackId),
    );
    _latestPresentation = _presentation;
    _subscription = widget.session.trackStates(widget.trackId).listen((next) {
      if (_disposed || connectionEpoch != _connectionEpoch) {
        return;
      }
      final presentation = _VolumePresentation.fromState(next);
      _latestPresentation = presentation;
      if (mounted && presentation != _presentation) {
        setState(() => _presentation = presentation);
      }
    });
    _sampleTimer = Timer.periodic(widget.samplePeriod, (_) {
      if (_disposed || connectionEpoch != _connectionEpoch || !mounted) {
        return;
      }
      final latest = _latestPresentation;
      if (latest != null && latest != _presentation) {
        setState(() => _presentation = latest);
      }
    });
  }

  void _disconnect() {
    _connectionEpoch++;
    _sampleTimer?.cancel();
    _sampleTimer = null;
    final subscription = _subscription;
    _subscription = null;
    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.onBuildRegion?.call('volume:${widget.trackId.value}');
    final muted = _presentation.muted;
    final volume = _presentation.trackVolume;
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
              child: SizedBox(
                height: AppSpacing.minimumInteractiveDimension,
                child: Slider(
                  key: ValueKey<String>('track-volume-${widget.trackId.value}'),
                  min: 0,
                  max: 1,
                  value: volume,
                  semanticFormatterCallback: (value) =>
                      '轨道音量 ${(value * 100).round()}%',
                  onChanged: (value) => unawaited(
                    widget.session.setTrackVolume(
                      widget.trackId,
                      Volume(value),
                    ),
                  ),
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

final class _VolumePresentation {
  const _VolumePresentation({required this.trackVolume, required this.muted});

  factory _VolumePresentation.fromState(TrackControllerState state) {
    return _VolumePresentation(
      trackVolume: state.trackVolume.value,
      muted: state.muted,
    );
  }

  final double trackVolume;
  final bool muted;

  @override
  bool operator ==(Object other) {
    return other is _VolumePresentation &&
        other.trackVolume == trackVolume &&
        other.muted == muted;
  }

  @override
  int get hashCode => Object.hash(trackVolume, muted);
}

void _validateSamplePeriod(Duration samplePeriod) {
  if (samplePeriod < const Duration(milliseconds: 200) ||
      samplePeriod > const Duration(milliseconds: 500)) {
    throw ArgumentError.value(
      samplePeriod,
      'samplePeriod',
      'must be between 200 and 500 milliseconds',
    );
  }
}
