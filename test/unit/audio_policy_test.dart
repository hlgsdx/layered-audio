import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/infrastructure/audio_policy.dart';

void main() {
  // 政策测试确保应用内部多轨混音不会悄然变成 duck 或 exclusive。
  for (final platform in const <String>[
    'ios',
    'macos',
    'android',
    'windows',
    'linux',
    'web',
  ]) {
    test('maps default application-mixing policy for $platform', () {
      const adapter = DefaultAudioPolicyAdapter();
      final mapping = adapter.map(
        AudioPolicy.applicationMixing,
        platform: platform,
      );

      expect(mapping.requestedPolicy, AudioPolicy.applicationMixing);
      expect(
        mapping.fidelity,
        platform == 'web'
            ? AudioPolicyFidelity.bestEffort
            : AudioPolicyFidelity.exact,
      );
      expect(mapping.usesExclusiveFocus, isFalse);
      expect(mapping.intentionallyDucksOtherAudio, isFalse);
    });
  }

  test('exclusive remains an explicit future extension', () {
    const adapter = DefaultAudioPolicyAdapter();
    final exclusive = adapter.map(AudioPolicy.exclusive, platform: 'future');

    expect(exclusive.requestedPolicy, AudioPolicy.exclusive);
    expect(exclusive.fidelity, AudioPolicyFidelity.bestEffort);
    expect(exclusive.usesExclusiveFocus, isTrue);
    expect(exclusive.intentionallyDucksOtherAudio, isFalse);
  });
}
