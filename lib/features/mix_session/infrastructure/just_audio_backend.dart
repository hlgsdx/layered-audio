// 按编译目标选择 just_audio 的原生初始化实现或空实现。
export 'just_audio_backend_stub.dart'
    if (dart.library.io) 'just_audio_backend_native.dart';
