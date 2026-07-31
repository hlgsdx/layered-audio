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

  /// 将领域音频策略映射为平台会话配置的适配器。
  final AudioPolicyAdapter _policyAdapter;

  /// 由本协调器拥有并在 dispose 时统一取消的系统事件订阅。
  final List<StreamSubscription<Object?>> _subscriptions =
      <StreamSubscription<Object?>>[];

  /// 当前运行时的中断事件接收者。
  AudioSessionEventHandler? _eventHandler;

  /// 当前尚未结束的中断身份；结束事件只消费这一份身份。
  String? _activeInterruptionId;

  /// 为没有系统 ID 的平台事件生成应用内配对身份。
  int _interruptionSequence = 0;

  /// 释放后拒绝配置和派发事件。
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
    // 只保留一个由应用拥有的中断监听器。每个 just_audio 播放器都以
    // handleInterruptions=false 创建，避免它们与聚合恢复计划发生竞态。
    //
    // AudioSessionConfiguration.music() 选择不可与其他应用混音的播放类别，
    // 使 iOS 可以将应用纳入 Now Playing。项目内各独立播放器仍会正常混音。
    // Android 保留 music 属性和增益策略，并关闭 pauseWhenDucked；这是当前
    // 后端能提供的最接近“不主动 duck”的配置。
    await session.configure(
      AudioSessionConfiguration.music().copyWith(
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
      // 每次 begin 都建立新的身份，应用层据此创建独立中断恢复计划。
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
    // 先清空活动身份，再派发结束事件，避免重入时重复结束同一中断。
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
