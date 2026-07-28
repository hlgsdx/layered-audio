/// 为周期性应用服务提供可替换时钟，生产环境使用系统时间，测试使用 fake。
abstract interface class Clock {
  DateTime get now;
}

/// 生产环境使用 UTC 系统时间，测试可以注入可控的 FakeClock。
final class SystemClock implements Clock {
  const SystemClock();

  @override
  DateTime get now => DateTime.now().toUtc();
}
