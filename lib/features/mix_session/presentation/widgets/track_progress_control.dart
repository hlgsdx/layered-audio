import 'dart:async';

import 'package:flutter/material.dart';
import 'package:layered_audio/app/theme/app_spacing.dart';
import 'package:layered_audio/app/theme/player_theme_extension.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';

/// 单条轨道按采样频率独立重建的进度区域。
///
/// 拖拽预览状态只保存在本地：用户释放滑块前，后端位置事件可以继续到达，
/// 但不会把滑块拽回原位置。
final class TrackProgressControl extends StatefulWidget {
  const TrackProgressControl({
    required this.session,
    required this.trackId,
    this.samplePeriod = const Duration(milliseconds: 250),
    this.onBuildRegion,
    super.key,
  }) : assert(samplePeriod >= const Duration(milliseconds: 200)),
       assert(samplePeriod <= const Duration(milliseconds: 500));

  /// 读取单轨状态并发送定位命令的会话控制器。
  final MixSessionController session;

  /// 本组件只订阅和控制的轨道身份。
  final ProjectTrackId trackId;

  /// 将后端高频位置采样为界面刷新频率。
  final Duration samplePeriod;

  /// 测试和性能诊断使用的区域构建回调。
  final void Function(String region)? onBuildRegion;

  @override
  State<TrackProgressControl> createState() => _TrackProgressControlState();
}

/// 连接单轨快照流并按界面采样周期刷新进度，拖拽时保留本地预览值。
final class _TrackProgressControlState extends State<TrackProgressControl> {
  /// 当前真正绘制的采样快照。
  late _ProgressPresentation _sampledPresentation;

  /// 订阅收到的最新快照，等待下一次采样时机。
  _ProgressPresentation? _latestPresentation;

  /// 当前轨道状态订阅。
  StreamSubscription<TrackControllerState>? _subscription;

  /// 驱动采样刷新而非驱动播放器的定时器。
  Timer? _sampleTimer;

  /// 拖拽中的本地预览值；为空时跟随采样状态。
  double? _dragMilliseconds;

  /// 每次重新连接递增，令旧订阅/定时器的迟到回调失效。
  var _connectionEpoch = 0;

  /// Widget 释放后拒绝处理订阅和定时器回调。
  var _disposed = false;

  @override
  void initState() {
    super.initState();
    _connect();
  }

  @override
  void didUpdateWidget(covariant TrackProgressControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session ||
        oldWidget.trackId != widget.trackId ||
        oldWidget.samplePeriod != widget.samplePeriod) {
      _dragMilliseconds = null;
      _disconnect();
      _connect();
    }
  }

  void _connect() {
    final connectionEpoch = ++_connectionEpoch;
    _validateSamplePeriod(widget.samplePeriod);
    _sampledPresentation = _ProgressPresentation.fromState(
      widget.session.trackState(widget.trackId),
    );
    _latestPresentation = _sampledPresentation;
    _subscription = widget.session.trackStates(widget.trackId).listen((state) {
      if (_disposed || connectionEpoch != _connectionEpoch) {
        return;
      }
      _latestPresentation = _ProgressPresentation.fromState(state);
    });
    // 位置流仍持续接收，但只有定时器把最新投影提交到 Widget 状态。
    _sampleTimer = Timer.periodic(widget.samplePeriod, (_) {
      if (_disposed || connectionEpoch != _connectionEpoch || !mounted) {
        return;
      }
      final latest = _latestPresentation;
      if (latest != null && latest != _sampledPresentation) {
        setState(() => _sampledPresentation = latest);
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
    widget.onBuildRegion?.call('progress:${widget.trackId.value}');
    final duration = _sampledPresentation.duration;
    final canSeek = duration != null && duration > Duration.zero;
    final position = _dragMilliseconds == null
        ? _sampledPresentation.position
        : Duration(milliseconds: _dragMilliseconds!.round());
    final visiblePosition = canSeek ? _clamp(position, duration) : position;
    final tokens =
        Theme.of(context).extension<PlayerThemeExtension>() ??
        const PlayerThemeExtension.dark();

    final slider = canSeek
        ? SizedBox(
            height: AppSpacing.minimumInteractiveDimension,
            child: SliderTheme(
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
                  if (_disposed || !mounted) {
                    return;
                  }
                  setState(() => _dragMilliseconds = value);
                },
                onChangeEnd: (value) {
                  if (_disposed || !mounted) {
                    return;
                  }
                  final target = Duration(milliseconds: value.round());
                  setState(() => _dragMilliseconds = null);
                  unawaited(widget.session.seekTrack(widget.trackId, target));
                },
              ),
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

/// 时长未知时显示的不可定位进度轨道。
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

/// 使用固定宽度显示时间文本，避免数字变化导致滑块横向跳动。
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

/// 进度组件需要的低频投影，隔离控制器中与进度无关的字段变化。
final class _ProgressPresentation {
  const _ProgressPresentation({required this.position, required this.duration});

  factory _ProgressPresentation.fromState(TrackControllerState state) {
    final snapshot = state.snapshot;
    return _ProgressPresentation(
      position: snapshot.position,
      duration: snapshot.duration,
    );
  }

  final Duration position;
  final Duration? duration;

  @override
  bool operator ==(Object other) {
    return other is _ProgressPresentation &&
        other.position == position &&
        other.duration == duration;
  }

  @override
  int get hashCode => Object.hash(position, duration);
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
