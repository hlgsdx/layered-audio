/// 为周期性应用服务提供可替换时钟，生产环境使用系统时间，测试使用 fake。
abstract interface class Clock {
  /// 返回当前 UTC 时间；实现可以在测试中替换为可控时间源。
  DateTime get now;
}

/// 生产环境使用 UTC 系统时间，测试可以注入可控的 FakeClock。
final class SystemClock implements Clock {
  /// 创建使用系统时钟的生产实现。
  const SystemClock();

  @override
  DateTime get now => DateTime.now().toUtc();
}
