import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';

import 'audio_policy.dart';

/// 系统音频事件回调；应用层收到后负责创建独立的中断恢复计划。
typedef AudioSessionEventHandler =
    Future<void> Function(AudioSessionEvent event);

/// 将 audio_session 的平台事件隔离在基础设施，并明确不自动恢复播放。
final class AudioSessionCoordinator {
  AudioSessionCoordinator({
    AudioPolicyAdapter policyAdapter = const DefaultAudioPolicyAdapter(),
  }) : _policyAdapter = policyAdapter;

  final AudioPolicyAdapter _policyAdapter;
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];
  AudioSessionEventHandler? _eventHandler;
  String? _activeInterruptionId;
  int _interruptionSequence = 0;
  bool _disposed = false;

  /// 配置音乐播放类别并开始监听中断、耳机拔出和输出设备变化。
  Future<AudioPolicyMapping> initialize({
    required AudioPolicy policy,
    required String platform,
    required AudioSessionEventHandler eventHandler,
  }) async {
    if (_disposed) {
      throw StateError('AudioSessionCoordinator is disposed');
    }
    _eventHandler = eventHandler;
    final mapping = _policyAdapter.map(policy, platform: platform);
    final session = await AudioSession.instance;
    // Keep one application-owned interruption listener. Individual just_audio
    // players are created with handleInterruptions=false so they cannot race
    // the aggregate resume plans.
    //
    // The iOS category option is explicit because AudioSessionConfiguration.music
    // alone selects playback but does not request mixWithOthers. Android keeps
    // the music attributes and gain policy without pauseWhenDucked, which is
    // the closest supported non-ducking configuration for this backend.
    await session.configure(
      AudioSessionConfiguration.music().copyWith(
        avAudioSessionCategoryOptions:
            AVAudioSessionCategoryOptions.mixWithOthers,
        androidWillPauseWhenDucked: false,
      ),
    );
    _subscriptions.add(
      session.interruptionEventStream.listen(_handleInterruption),
    );
    _subscriptions.add(
      session.becomingNoisyEventStream.listen((_) {
        unawaited(
          _dispatch(const AudioSessionEvent(AudioSessionEventType.routeLoss)),
        );
      }),
    );
    _subscriptions.add(
      session.devicesChangedEventStream.listen((event) {
        if (event.devicesRemoved.isNotEmpty) {
          unawaited(
            _dispatch(const AudioSessionEvent(AudioSessionEventType.routeLoss)),
          );
        }
      }),
    );
    return mapping;
  }

  /// 结束监听并释放应用持有的订阅，不隐式触发播放或恢复。
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _eventHandler = null;
  }

  void _handleInterruption(AudioInterruptionEvent event) {
    if (event.begin) {
      _interruptionSequence++;
      _activeInterruptionId = 'interruption-$_interruptionSequence';
      unawaited(
        _dispatch(
          AudioSessionEvent(
            AudioSessionEventType.interruptionBegan,
            interruptionId: _activeInterruptionId,
          ),
        ),
      );
      return;
    }
    final interruptionId = _activeInterruptionId;
    _activeInterruptionId = null;
    unawaited(
      _dispatch(
        AudioSessionEvent(
          AudioSessionEventType.interruptionEnded,
          interruptionId: interruptionId,
        ),
      ),
    );
  }

  Future<void> _dispatch(AudioSessionEvent event) async {
    if (_disposed) {
      return;
    }
    final handler = _eventHandler;
    if (handler != null) {
      await handler(event);
    }
  }
}
