import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';

/// A sampled, independently rebuilding progress region for one track.
///
/// Drag preview is deliberately local: backend position events can continue
/// arriving without pulling the thumb back until the user releases it.
final class TrackProgressControl extends StatefulWidget {
  const TrackProgressControl({
    required this.session,
    required this.trackId,
    this.samplePeriod = const Duration(milliseconds: 250),
    super.key,
  }) : assert(samplePeriod >= const Duration(milliseconds: 200)),
       assert(samplePeriod <= const Duration(milliseconds: 500));

  final MixSessionController session;
  final ProjectTrackId trackId;
  final Duration samplePeriod;

  @override
  State<TrackProgressControl> createState() => _TrackProgressControlState();
}

final class _TrackProgressControlState extends State<TrackProgressControl> {
  late TrackControllerState _sampledState;
  TrackControllerState? _latestState;
  StreamSubscription<TrackControllerState>? _subscription;
  Timer? _sampleTimer;
  double? _dragMilliseconds;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant TrackProgressControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.trackId != widget.trackId) {
      _dragMilliseconds = null;
      _disconnect();
      _connect();
    }
  }

  void _connect() {
    _sampledState = widget.session.trackState(widget.trackId);
    _subscription = widget.session.trackStates(widget.trackId).listen((state) {
      _latestState = state;
    });
    _sampleTimer = Timer.periodic(widget.samplePeriod, (_) {
      final latest = _latestState;
      if (latest != null && mounted) {
        setState(() => _sampledState = latest);
      }
    });
  }

  void _disconnect() {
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
    _disconnect();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _sampledState.snapshot;
    final duration = snapshot.duration;
    final canSeek = duration != null && duration > Duration.zero;
    final position = _dragMilliseconds == null
        ? snapshot.position
        : Duration(milliseconds: _dragMilliseconds!.round());
    final visiblePosition = canSeek ? _clamp(position, duration) : position;
    final tokens =
        Theme.of(context).extension<PlayerThemeExtension>() ??
        const PlayerThemeExtension.dark();

    final slider = canSeek
        ? SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 20),
              activeTrackColor: tokens.sliderActive,
              inactiveTrackColor: tokens.sliderInactive,
            ),
            child: Slider(
              key: ValueKey<String>('track-seek-${widget.trackId.value}'),
              min: 0,
              max: duration.inMilliseconds.toDouble(),
              value: visiblePosition.inMilliseconds
                  .clamp(0, duration.inMilliseconds)
                  .toDouble(),
              semanticFormatterCallback: (value) =>
                  '播放位置 ${_formatDuration(Duration(milliseconds: value.round()))}',
              onChanged: (value) {
                setState(() => _dragMilliseconds = value);
              },
              onChangeEnd: (value) {
                final target = Duration(milliseconds: value.round());
                setState(() => _dragMilliseconds = null);
                unawaited(widget.session.seekTrack(widget.trackId, target));
              },
            ),
          )
        : _UnknownProgressTrack(color: tokens.sliderInactive);
    return Semantics(
      container: true,
      label: canSeek ? '播放进度' : '播放进度不可用，时长未知',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labels = <Widget>[
            _TimeSlot(value: _formatDuration(visiblePosition), alignEnd: true),
            _TimeSlot(
              value: duration == null ? '未知' : _formatDuration(duration),
            ),
          ];
          if (constraints.maxWidth < 260) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: labels,
                ),
                slider,
              ],
            );
          }
          return Row(
            children: <Widget>[
              labels.first,
              const SizedBox(width: 6),
              Expanded(child: slider),
              const SizedBox(width: 6),
              labels.last,
            ],
          );
        },
      ),
    );
  }
}

final class _UnknownProgressTrack extends StatelessWidget {
  const _UnknownProgressTrack({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey<String>('track-seek-unavailable'),
      height: 44,
      child: Center(
        child: Container(
          height: 2,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      ),
    );
  }
}

final class _TimeSlot extends StatelessWidget {
  const _TimeSlot({required this.value, this.alignEnd = false});

  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 54,
      child: Text(
        value,
        textAlign: alignEnd ? TextAlign.end : TextAlign.start,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

Duration _clamp(Duration value, Duration upperBound) {
  if (value.isNegative) {
    return Duration.zero;
  }
  return value > upperBound ? upperBound : value;
}

String formatTrackDuration(Duration duration) => _formatDuration(duration);

String _formatDuration(Duration duration) {
  final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
  final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
  final hours = duration.inHours;
  return hours == 0 ? '$minutes:$seconds' : '$hours:$minutes:$seconds';
}
