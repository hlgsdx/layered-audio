import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/core/lifecycle/clock.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 一次批量 checkpoint 的不可变轨道状态。
final class TrackCheckpoint {
  TrackCheckpoint({
    required Duration position,
    required this.volume,
    required this.muted,
    required this.completed,
  }) : position = validatePlaybackPosition(position);

  final Duration position;
  final Volume volume;
  final bool muted;
  final bool completed;
}

/// 持久化层实现的批量写入边界；写入失败不会改变内存中的最新状态。
abstract interface class CheckpointSink {
  Future<void> persist(Map<ProjectTrackId, TrackCheckpoint> checkpoints);
}

/// 将高频位置事件压缩为 15 秒 checkpoint 和语义事件 flush。
final class CheckpointCoordinator {
  CheckpointCoordinator({
    required this.clock,
    required this.sink,
    this.persistMasterVolume,
    this.period = const Duration(seconds: 15),
    this.controlDebounce = const Duration(milliseconds: 300),
  }) : _lastFlushAt = clock.now;

  final Clock clock;
  final CheckpointSink sink;
  final Future<void> Function(Volume volume)? persistMasterVolume;
  final Duration period;
  final Duration controlDebounce;
  final Map<ProjectTrackId, TrackCheckpoint> _latest =
      <ProjectTrackId, TrackCheckpoint>{};
  Volume? _latestMasterVolume;
  int _revision = 0;
  DateTime _lastFlushAt;
  Timer? _controlTimer;
  Future<void> _flushTail = Future<void>.value();
  bool _dirty = false;
  bool _disposed = false;

  /// 测试和诊断使用的当前待写入状态数量。
  int get pendingCount =>
      _latest.length + (_latestMasterVolume == null ? 0 : 1);

  /// 记录最新值但不触发数据库写入，避免 position event 放大写入次数。
  void record(ProjectTrackId trackId, TrackCheckpoint checkpoint) {
    _ensureActive();
    _latest[trackId] = checkpoint;
    _dirty = true;
    _revision++;
  }

  /// 记录项目级 master volume；与轨道 checkpoint 共享同一批次边界。
  void recordMasterVolume(Volume volume) {
    _ensureActive();
    _latestMasterVolume = volume;
    _dirty = true;
    _revision++;
  }

  /// 播放期间按 fake/真实时钟检查是否已经到达 15 秒批处理点。
  Future<void> onPeriodicTick() async {
    _ensureActive();
    if (_dirty && clock.now.difference(_lastFlushAt) >= period) {
      await flush();
    }
  }

  /// 暂停、停止、seek、完成、移除、项目切换等语义事件立即 flush。
  Future<void> onSemanticEvent() async {
    _ensureActive();
    await flush();
  }

  /// 控件拖动期间只更新内存，交互结束时安排一次有界 debounce 写入。
  void scheduleControlFlush() {
    _ensureActive();
    _controlTimer?.cancel();
    _controlTimer = Timer(controlDebounce, () {
      unawaited(flush());
    });
  }

  /// 提交控件交互的最终值，避免等待 debounce。
  Future<void> flushControlNow() async {
    _ensureActive();
    _controlTimer?.cancel();
    _controlTimer = null;
    await flush();
  }

  /// 写入最新批次；失败时保留 dirty 状态，以便下一次 checkpoint 重试。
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

  /// 释放定时器；释放前不隐式吞掉失败，调用方可先执行语义 flush。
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
