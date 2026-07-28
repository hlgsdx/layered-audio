import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/infrastructure/audio_policy.dart';

void main() {
  // 政策测试确保 mix-with-others 不会悄然变成 duck 或 exclusive。
  test('default policy mixes without ducking or exclusive focus', () {
    const adapter = DefaultAudioPolicyAdapter();
    final mapping = adapter.map(AudioPolicy.mixWithOthers, platform: 'macos');

    expect(mapping.fidelity, AudioPolicyFidelity.exact);
    expect(mapping.usesExclusiveFocus, isFalse);
    expect(mapping.intentionallyDucksOtherAudio, isFalse);
  });

  test('web reports best effort fidelity and exclusive remains extensible', () {
    const adapter = DefaultAudioPolicyAdapter();
    final web = adapter.map(AudioPolicy.mixWithOthers, platform: 'web');
    final exclusive = adapter.map(AudioPolicy.exclusive, platform: 'future');

    expect(web.fidelity, AudioPolicyFidelity.bestEffort);
    expect(exclusive.usesExclusiveFocus, isTrue);
    expect(exclusive.intentionallyDucksOtherAudio, isFalse);
  });
}
