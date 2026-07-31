import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/core/lifecycle/clock.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 一次批量检查点中的不可变轨道状态。
final class TrackCheckpoint {
  TrackCheckpoint({
    required Duration position,
    required this.volume,
    required this.muted,
    required this.completed,
  }) : position = validatePlaybackPosition(position);

  /// 最近一次可恢复的位置；构造时拒绝负值。
  final Duration position;

  /// 检查点中保存的轨道音量。
  final Volume volume;

  /// 检查点中保存的静音状态。
  final bool muted;

  /// 是否已完成播放，用于恢复时决定是否停留在末尾。
  final bool completed;
}

/// 持久化层实现的批量写入边界；写入失败不会改变内存中的最新状态。
abstract interface class CheckpointSink {
  Future<void> persist(Map<ProjectTrackId, TrackCheckpoint> checkpoints);
}

/// 将高频位置事件压缩为每 15 秒一次的检查点，并在语义事件发生时立即
/// 刷新。
final class CheckpointCoordinator {
  CheckpointCoordinator({
    required this.clock,
    required this.sink,
    this.persistMasterVolume,
    this.period = const Duration(seconds: 15),
    this.controlDebounce = const Duration(milliseconds: 300),
  }) : _lastFlushAt = clock.now;

  /// 可替换时钟，生产使用系统时间，测试可推进时间而不等待真实秒数。
  final Clock clock;

  /// 批量写入数据库的目标边界。
  final CheckpointSink sink;

  /// 可选的项目级主音量写入回调。
  final Future<void> Function(Volume volume)? persistMasterVolume;

  /// 播放期间允许位置状态留在内存中的最大时间窗口。
  final Duration period;

  /// 音量/静音等控件停止变化后等待的写入窗口。
  final Duration controlDebounce;

  /// 每条轨道最近一次待写入检查点，后续事件覆盖同一轨道旧值。
  final Map<ProjectTrackId, TrackCheckpoint> _latest =
      <ProjectTrackId, TrackCheckpoint>{};

  /// 最近一次待写入的项目主音量。
  Volume? _latestMasterVolume;

  /// 每次记录事件递增，用于判断写入期间是否又产生了新值。
  int _revision = 0;

  /// 上一次成功完成批量写入的时间。
  DateTime _lastFlushAt;

  /// 控件防抖计时器；语义事件刷新时会取消它。
  Timer? _controlTimer;

  /// 串行化中的写入尾部，避免并发 flush 交叉覆盖。
  Future<void> _flushTail = Future<void>.value();

  /// 是否存在尚未成功写入的内存状态。
  bool _dirty = false;

  /// 释放后拒绝继续记录或刷新。
  bool _disposed = false;

  /// 测试和诊断使用的当前待写入状态数量。
  int get pendingCount =>
      _latest.length + (_latestMasterVolume == null ? 0 : 1);

  /// 记录最新值但不触发数据库写入，避免位置事件放大写入次数。
  void record(ProjectTrackId trackId, TrackCheckpoint checkpoint) {
    _ensureActive();
    _latest[trackId] = checkpoint;
    _dirty = true;
    _revision++;
  }

  /// 记录项目级主音量；与轨道检查点共享同一批次边界。
  void recordMasterVolume(Volume volume) {
    _ensureActive();
    _latestMasterVolume = volume;
    _dirty = true;
    _revision++;
  }

  /// 播放期间按测试或真实时钟检查是否已经到达 15 秒批处理点。
  Future<void> onPeriodicTick() async {
    _ensureActive();
    if (_dirty && clock.now.difference(_lastFlushAt) >= period) {
      await flush();
    }
  }

  /// 暂停、停止、定位、完成、移除、项目切换等语义事件立即刷新。
  Future<void> onSemanticEvent() async {
    _ensureActive();
    await flush();
  }

  /// 控件拖动期间只更新内存，交互结束时安排一次有界防抖写入。
  void scheduleControlFlush() {
    _ensureActive();
    _controlTimer?.cancel();
    _controlTimer = Timer(controlDebounce, () {
      unawaited(flush());
    });
  }

  /// 提交控件交互的最终值，避免等待防抖计时器。
  Future<void> flushControlNow() async {
    _ensureActive();
    _controlTimer?.cancel();
    _controlTimer = null;
    await flush();
  }

  /// 写入最新批次；失败时保留待写入状态，以便下一次检查点重试。
  Future<void> flush() async {
    _ensureActive();
    final next = _flushTail.then((_) => _flushOnce());
    _flushTail = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    await next;
  }

  /// 串行提交批次，避免语义事件和关闭事件同时 flush 时覆盖新记录。
  Future<void> _flushOnce() async {
    if (!_dirty) {
      return;
    }
    final batch = Map<ProjectTrackId, TrackCheckpoint>.unmodifiable(_latest);
    final masterVolume = _latestMasterVolume;
    final revision = _revision;
    try {
      // 批次快照保证本轮写入使用同一组值；写入期间产生的新事件留给下一轮。
      await sink.persist(batch);
      if (masterVolume != null) {
        final persist = persistMasterVolume;
        if (persist == null) {
          throw DatabaseFailure(
            userMessage: 'Master volume checkpoint sink is unavailable',
            diagnosticMetadata: const <String, String>{
              'operation': 'persist_master_volume_checkpoint',
            },
          );
        }
        await persist(masterVolume);
      }
      if (revision == _revision) {
        // 只有期间没有新事件时才清空 dirty；否则保留新批次等待下一轮提交。
        _dirty = false;
        _latestMasterVolume = null;
      }
      _lastFlushAt = clock.now;
    } catch (error, stackTrace) {
      throw error is DatabaseFailure
          ? error
          : DatabaseFailure(cause: error, stackTrace: stackTrace);
    }
  }

  /// 释放定时器；释放前不隐式吞掉失败，调用方可先执行语义刷新。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _controlTimer?.cancel();
    _controlTimer = null;
    _disposed = true;
  }

  void _ensureActive() {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
  }
}
