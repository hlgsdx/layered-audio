import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';

/// Independent transport controls for one track.
///
/// This widget does not recreate completed-track playback behavior. Its replay
/// action delegates to [MixSessionController.playTrack], where that behavior is
/// already defined.
final class TrackTransportControls extends StatefulWidget {
  const TrackTransportControls({
    required this.session,
    required this.trackId,
    this.onRetry,
    super.key,
  });

  final MixSessionController session;
  final ProjectTrackId trackId;

  /// Existing reload/import presentation flow, if the caller can provide one.
  final Future<void> Function()? onRetry;

  @override
  State<TrackTransportControls> createState() => _TrackTransportControlsState();
}

final class _TrackTransportControlsState extends State<TrackTransportControls> {
  static const _skipInterval = Duration(seconds: 10);

  late TrackControllerState _state;
  StreamSubscription<TrackControllerState>? _subscription;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant TrackTransportControls oldWidget) {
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
      if (_transportPresentationChanged(_state, next) && mounted) {
        setState(() => _state = next);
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
    final snapshot = _state.snapshot;
    final loading =
        snapshot.phase == TrackPlaybackPhase.loading ||
        snapshot.phase == TrackPlaybackPhase.buffering;
    final failed = snapshot.phase == TrackPlaybackPhase.failed;
    final canSeek =
        snapshot.duration != null && snapshot.duration! > Duration.zero;
    final isPlaying = snapshot.countsAsPlaying;
    final completed = snapshot.phase == TrackPlaybackPhase.completed;
    final primaryLabel = completed
        ? '从头重播'
        : isPlaying
        ? '暂停'
        : '播放';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _SecondaryTransportButton(
              key: ValueKey<String>('track-back-10-${widget.trackId.value}'),
              label: '后退 10 秒',
              icon: Icons.replay_10,
              enabled: canSeek && !loading && !failed,
              onPressed: () => _skip(-_skipInterval),
            ),
            const SizedBox(width: AppSpacing.medium),
            SizedBox(
              key: ValueKey<String>('track-play-${widget.trackId.value}'),
              width: 52,
              height: 52,
              child: Semantics(
                button: true,
                label: primaryLabel,
                child: Tooltip(
                  message: primaryLabel,
                  child: Material(
                    color: AppColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: loading || failed ? null : _playPause,
                      child: Center(
                        child: loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.background,
                                ),
                              )
                            : Icon(
                                completed
                                    ? Icons.replay
                                    : isPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                color: AppColors.background,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.medium),
            _SecondaryTransportButton(
              key: ValueKey<String>('track-forward-10-${widget.trackId.value}'),
              label: '前进 10 秒',
              icon: Icons.forward_10,
              enabled: canSeek && !loading && !failed,
              onPressed: () => _skip(_skipInterval),
            ),
          ],
        ),
        if (loading) _LoadingTreatment(phase: snapshot.phase),
        if (failed)
          _FailureTreatment(
            failure: snapshot.failure!,
            onRetry: widget.onRetry,
          ),
      ],
    );
  }

  Future<void> _playPause() async {
    if (_state.snapshot.countsAsPlaying) {
      await widget.session.pauseTrack(widget.trackId);
    } else {
      await widget.session.playTrack(widget.trackId);
    }
  }

  Future<void> _skip(Duration offset) async {
    final duration = _state.snapshot.duration;
    if (duration == null || duration <= Duration.zero) {
      return;
    }
    final rawTarget = _state.snapshot.position + offset;
    final target = rawTarget.isNegative
        ? Duration.zero
        : rawTarget > duration
        ? duration
        : rawTarget;
    await widget.session.seekTrack(widget.trackId, target);
  }
}

final class _SecondaryTransportButton extends StatelessWidget {
  const _SecondaryTransportButton({
    required super.key,
    required this.label,
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool enabled;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppSpacing.minimumInteractiveDimension,
      height: AppSpacing.minimumInteractiveDimension,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: label,
        child: IconButton(
          tooltip: label,
          onPressed: enabled ? () => unawaited(onPressed()) : null,
          icon: Icon(icon),
        ),
      ),
    );
  }
}

final class _LoadingTreatment extends StatelessWidget {
  const _LoadingTreatment({required this.phase});

  final TrackPlaybackPhase phase;

  @override
  Widget build(BuildContext context) {
    final label = phase == TrackPlaybackPhase.buffering ? '缓冲中' : '加载中';
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xSmall),
      child: Semantics(
        liveRegion: true,
        label: label,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: AppSpacing.xSmall),
            Text(label),
          ],
        ),
      ),
    );
  }
}

final class _FailureTreatment extends StatelessWidget {
  const _FailureTreatment({required this.failure, this.onRetry});

  final ApplicationFailure failure;
  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xSmall),
      child: Semantics(
        liveRegion: true,
        label: '播放失败：${failure.userMessage}',
        child: Row(
          children: <Widget>[
            const Icon(Icons.error_outline, color: AppColors.danger, size: 18),
            const SizedBox(width: AppSpacing.xSmall),
            Expanded(
              child: Text(
                failure.userMessage,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onRetry != null)
              TextButton(
                key: const ValueKey<String>('track-retry'),
                onPressed: () => unawaited(onRetry!()),
                child: const Text('重试'),
              )
            else
              Tooltip(
                message: failure.diagnosticMetadata.entries
                    .map((entry) => '${entry.key}: ${entry.value}')
                    .join('\n'),
                child: const Icon(Icons.info_outline, size: 18),
              ),
          ],
        ),
      ),
    );
  }
}

bool _transportPresentationChanged(
  TrackControllerState previous,
  TrackControllerState next,
) {
  final oldSnapshot = previous.snapshot;
  final newSnapshot = next.snapshot;
  return oldSnapshot.phase != newSnapshot.phase ||
      oldSnapshot.playRequested != newSnapshot.playRequested ||
      oldSnapshot.duration != newSnapshot.duration ||
      oldSnapshot.failure?.code != newSnapshot.failure?.code ||
      oldSnapshot.failure?.userMessage != newSnapshot.failure?.userMessage;
}
