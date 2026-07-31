import 'package:layered_audio/features/mix_session/domain/session_state.dart';

/// 平台适配器对应用音频政策的实际表达和诊断说明。
final class AudioPolicyMapping {
  /// 记录请求的音频政策、平台实际保真度以及底层焦点行为。
  const AudioPolicyMapping({
    required this.requestedPolicy,
    required this.fidelity,
    required this.usesExclusiveFocus,
    required this.intentionallyDucksOtherAudio,
    required this.diagnostic,
  });

  /// 应用请求的领域音频策略。
  final AudioPolicy requestedPolicy;

  /// 当前平台对该策略的实现保真度。
  final AudioPolicyFidelity fidelity;

  /// 是否请求了平台级独占音频焦点。
  final bool usesExclusiveFocus;

  /// 是否会主动压低其他应用音频。
  final bool intentionallyDucksOtherAudio;

  /// 面向诊断的适配说明，不作为业务判断依据。
  final String diagnostic;
}

/// 不依赖 audio_session 插件类型的政策映射边界。
abstract interface class AudioPolicyAdapter {
  /// 将领域音频政策转换为当前平台可执行的适配结果。
  AudioPolicyMapping map(AudioPolicy policy, {required String platform});
}

/// MVP 默认保证应用内部多轨混音，不主动 duck，也不请求独占焦点。
final class DefaultAudioPolicyAdapter implements AudioPolicyAdapter {
  const DefaultAudioPolicyAdapter();

  @override
  AudioPolicyMapping map(AudioPolicy policy, {required String platform}) {
    if (policy == AudioPolicy.exclusive) {
      return AudioPolicyMapping(
        requestedPolicy: policy,
        fidelity: AudioPolicyFidelity.bestEffort,
        usesExclusiveFocus: true,
        intentionallyDucksOtherAudio: false,
        diagnostic:
            'Future exclusive policy is reserved; no MVP caller should select it.',
      );
    }
    final fidelity = platform == 'web'
        ? AudioPolicyFidelity.bestEffort
        : AudioPolicyFidelity.exact;
    return AudioPolicyMapping(
      requestedPolicy: policy,
      fidelity: fidelity,
      usesExclusiveFocus: false,
      intentionallyDucksOtherAudio: false,
      diagnostic: 'Application-internal multi-track mixing for $platform.',
    );
  }
}

/// 由平台适配器转成会话命令的系统音频事件。
enum AudioSessionEventType { interruptionBegan, interruptionEnded, routeLoss }

final class AudioSessionEvent {
  /// 创建一个平台音频事件；中断事件可携带用于配对的身份。
  const AudioSessionEvent(this.type, {this.interruptionId});

  /// 事件类型，区分中断开始、结束和输出路由丢失。
  final AudioSessionEventType type;

  /// 与开始事件配对的中断身份；路由丢失等事件可以为空。
  final String? interruptionId;
}
