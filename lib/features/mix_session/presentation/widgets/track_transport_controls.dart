import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';

/// 单条轨道独立的播放传输控制。
///
/// 此组件不重复实现已完成轨道的重播语义；重播操作委托给
/// [MixSessionController.playTrack]，由会话层统一定义行为。
final class TrackTransportControls extends StatefulWidget {
  const TrackTransportControls({
    required this.session,
    required this.trackId,
    this.samplePeriod = const Duration(milliseconds: 250),
    this.onRetry,
    this.onBuildRegion,
    super.key,
  }) : assert(samplePeriod >= const Duration(milliseconds: 200)),
       assert(samplePeriod <= const Duration(milliseconds: 500));

  /// 读取和发送单轨播放、暂停、停止及定位命令的会话控制器。
  final MixSessionController session;

  /// 本组件只展示的轨道身份。
  final ProjectTrackId trackId;

  /// 对后端高频快照进行界面采样的周期。
  final Duration samplePeriod;

  /// 调用方能够提供时，复用已有的重新加载/导入界面流程。
  final Future<void> Function()? onRetry;
  final void Function(String region)? onBuildRegion;

  @override
  State<TrackTransportControls> createState() => _TrackTransportControlsState();
}

/// 以有限采样频率订阅单轨状态，并把命令委托给会话控制器。
final class _TrackTransportControlsState extends State<TrackTransportControls> {
  /// 快进/快退按钮使用的固定步长。
  static const _skipInterval = Duration(seconds: 10);

  /// 当前传输区域正在绘制的最小状态投影。
  late _TransportPresentation _presentation;

  /// 状态流收到但尚未采样提交的最新投影。
  _TransportPresentation? _latestPresentation;

  /// 当前轨道的状态订阅。
  StreamSubscription<TrackControllerState>? _subscription;

  /// 只驱动界面刷新，不向播放器发出命令。
  Timer? _sampleTimer;

  /// 重新连接后的身份令牌，用于忽略旧异步回调。
  var _connectionEpoch = 0;

  /// 释放后拒绝使用订阅和定时器回调。
  var _disposed = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant TrackTransportControls oldWidget) {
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
    _presentation = _TransportPresentation.fromState(
      widget.session.trackState(widget.trackId),
    );
    _latestPresentation = _presentation;
    _subscription = widget.session.trackStates(widget.trackId).listen((next) {
      if (_disposed || connectionEpoch != _connectionEpoch) {
        return;
      }
      final presentation = _TransportPresentation.fromState(next);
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
    widget.onBuildRegion?.call('transport:${widget.trackId.value}');
    final loading = _presentation.loading;
    final failed = _presentation.failed;
    final canSeek = _presentation.canSeek;
    final isPlaying = _presentation.countsAsPlaying;
    final completed = _presentation.completed;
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
        if (loading) _LoadingTreatment(phase: _presentation.phase),
        if (failed)
          _FailureTreatment(
            failure: _presentation.failure!,
            onRetry: widget.onRetry,
          ),
      ],
    );
  }

  Future<void> _playPause() async {
    if (_presentation.countsAsPlaying) {
      await widget.session.pauseTrack(widget.trackId);
    } else {
      await widget.session.playTrack(widget.trackId);
    }
  }

  Future<void> _skip(Duration offset) async {
    final duration = _presentation.duration;
    if (duration == null || duration <= Duration.zero) {
      return;
    }
    final position = _latestPresentation?.position ?? _presentation.position;
    final rawTarget = position + offset;
    // 界面层先裁剪目标，领域层仍会再次校验，避免滑块/按钮产生越界 seek。
    final target = rawTarget.isNegative
        ? Duration.zero
        : rawTarget > duration
        ? duration
        : rawTarget;
    await widget.session.seekTrack(widget.trackId, target);
  }
}

/// 轨道前进/后退等次级传输操作的统一按钮外观。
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

/// 加载或缓冲阶段的轻量状态提示。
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

/// 播放失败提示，按调用方是否提供重试动作显示按钮或诊断信息。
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

/// 传输控制所需的状态投影，用于降低无关状态导致的重建次数。
final class _TransportPresentation {
  const _TransportPresentation({
    required this.phase,
    required this.playRequested,
    required this.position,
    required this.duration,
    required this.failureCode,
    required this.failureMessage,
    required this.failureMetadata,
    required this.failure,
  });

  factory _TransportPresentation.fromState(TrackControllerState state) {
    final snapshot = state.snapshot;
    final failure = snapshot.failure;
    return _TransportPresentation(
      phase: snapshot.phase,
      playRequested: snapshot.playRequested,
      position: snapshot.position,
      duration: snapshot.duration,
      failureCode: failure?.code,
      failureMessage: failure?.userMessage,
      failureMetadata: failure?.diagnosticMetadata.toString(),
      failure: failure,
    );
  }

  final TrackPlaybackPhase phase;
  final bool playRequested;
  final Duration position;
  final Duration? duration;
  final ApplicationFailureCode? failureCode;
  final String? failureMessage;
  final String? failureMetadata;
  final ApplicationFailure? failure;

  bool get loading =>
      phase == TrackPlaybackPhase.loading ||
      phase == TrackPlaybackPhase.buffering;
  bool get failed => phase == TrackPlaybackPhase.failed;
  bool get canSeek => duration != null && duration! > Duration.zero;
  bool get countsAsPlaying =>
      phase == TrackPlaybackPhase.playing ||
      (phase == TrackPlaybackPhase.buffering && playRequested);
  bool get completed => phase == TrackPlaybackPhase.completed;

  @override
  bool operator ==(Object other) {
    return other is _TransportPresentation &&
        other.phase == phase &&
        other.playRequested == playRequested &&
        other.duration == duration &&
        other.failureCode == failureCode &&
        other.failureMessage == failureMessage &&
        other.failureMetadata == failureMetadata;
  }

  @override
  int get hashCode => Object.hash(
    phase,
    playRequested,
    duration,
    failureCode,
    failureMessage,
    failureMetadata,
  );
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
