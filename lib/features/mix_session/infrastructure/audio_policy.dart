import 'package:layered_audio/features/mix_session/domain/session_state.dart';

/// 平台适配器对应用音频政策的实际表达和诊断说明。
final class AudioPolicyMapping {
  const AudioPolicyMapping({
    required this.requestedPolicy,
    required this.fidelity,
    required this.usesExclusiveFocus,
    required this.intentionallyDucksOtherAudio,
    required this.diagnostic,
  });

  final AudioPolicy requestedPolicy;
  final AudioPolicyFidelity fidelity;
  final bool usesExclusiveFocus;
  final bool intentionallyDucksOtherAudio;
  final String diagnostic;
}

/// 不依赖 audio_session 插件类型的政策映射边界。
abstract interface class AudioPolicyAdapter {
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
  const AudioSessionEvent(this.type, {this.interruptionId});

  final AudioSessionEventType type;
  final String? interruptionId;
}
