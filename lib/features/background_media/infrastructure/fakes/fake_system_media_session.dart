// 提供不依赖真实系统媒体插件的确定性会话 fake。

import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/background_media/domain/system_media_models.dart';
import 'package:layered_audio/features/background_media/domain/system_media_session.dart';

/// fake 可注入失败的边界操作。
enum FakeSystemMediaSessionOperation {
  initialize,
  bind,
  unbind,
  publish,
  play,
  pause,
  dispose,
}

/// fake 模拟的系统远程命令。
enum FakeSystemMediaRemoteCommand { play, pause }

/// 一次 fake 远程命令记录。
final class FakeSystemMediaRemoteCommandRecord {
  /// 创建一条远程命令记录。
  FakeSystemMediaRemoteCommandRecord({
    required this.command,
    required this.generation,
  });

  /// 收到的命令。
  final FakeSystemMediaRemoteCommand command;

  /// 命令被送达时的绑定 generation。
  final int? generation;

  /// 命令执行失败时的结构化失败。
  ApplicationFailure? failure;
}

/// fake 的一次性或持续失败配置。
final class FakeSystemMediaSessionFailurePlan {
  /// 创建失败配置。
  const FakeSystemMediaSessionFailurePlan({
    this.failures =
        const <FakeSystemMediaSessionOperation, ApplicationFailure>{},
  });

  /// 按边界操作注入的失败。
  final Map<FakeSystemMediaSessionOperation, ApplicationFailure> failures;

  /// 查询一个操作的注入失败。
  ApplicationFailure? forOperation(FakeSystemMediaSessionOperation operation) =>
      failures[operation];
}

/// 记录绑定、发布、远程命令和资源生命周期的 plugin-neutral fake。
final class FakeSystemMediaSession implements SystemMediaSession {
  /// 创建一个默认不自动初始化的 fake。
  FakeSystemMediaSession({
    this.platform = 'fake',
    this.failurePlan = const FakeSystemMediaSessionFailurePlan(),
  });

  /// fake 报告的非敏感平台标识。
  final String platform;

  /// 当前持续失败配置。
  final FakeSystemMediaSessionFailurePlan failurePlan;

  /// 所有成功收到的绑定。
  final List<SystemMediaSessionBinding> bindings =
      <SystemMediaSessionBinding>[];

  /// 所有成功绑定的 generation，顺序与 [bindings] 一致。
  final List<int> bindingGenerations = <int>[];

  /// 所有解除过的 generation。
  final List<int> unboundGenerations = <int>[];

  /// publish 调用收到的完整项目级快照。
  final List<ProjectMediaSessionSnapshot> publications =
      <ProjectMediaSessionSnapshot>[];

  /// publish 调用收到的项目级 metadata。
  final List<ProjectMediaMetadata> metadataPublications =
      <ProjectMediaMetadata>[];

  /// publish 调用收到的聚合状态。
  final List<SystemMediaPlaybackState> statePublications =
      <SystemMediaPlaybackState>[];

  /// publish 调用收到的系统控制集合。
  final List<Set<SystemMediaControl>> controlPublications =
      <Set<SystemMediaControl>>[];

  /// 绑定状态流收到的状态；与显式 publish 记录分开，便于断言订阅行为。
  final List<SystemMediaPlaybackState> streamedStates =
      <SystemMediaPlaybackState>[];

  /// 收到的远程命令及其结果。
  final List<FakeSystemMediaRemoteCommandRecord> remoteCommands =
      <FakeSystemMediaRemoteCommandRecord>[];

  /// 注入或翻译后实际暴露给调用方的失败历史。
  final List<ApplicationFailure> failures = <ApplicationFailure>[];

  /// 通过 [injectFailure] 添加的失败。
  final List<ApplicationFailure> injectedFailures = <ApplicationFailure>[];

  /// bind 创建的每一个状态订阅。
  final List<StreamSubscription<SystemMediaPlaybackState>> subscriptions =
      <StreamSubscription<SystemMediaPlaybackState>>[];

  /// 当前活动绑定；没有绑定时为 null。
  SystemMediaSessionBinding? get activeBinding => _activeBinding;

  /// 当前是否已初始化。
  bool get isInitialized => _initialized;

  /// 当前是否已释放。
  bool get isDisposed => _disposed;

  /// 成功释放的次数；重复 dispose 保持为 1。
  int get disposeCount => _disposeCount;

  /// dispose 调用尝试次数，供重复生命周期测试使用。
  int get disposeAttemptCount => _disposeAttempts;

  /// 已创建的状态订阅数量。
  int get subscriptionCount => subscriptions.length;

  /// 已取消订阅的数量。
  int get canceledSubscriptionCount => _canceledSubscriptionCount;

  /// 尚未由 fake 取消的状态订阅数量。
  int get activeSubscriptionCount =>
      subscriptionCount - canceledSubscriptionCount;

  /// 元数据发布的兼容别名。
  List<ProjectMediaMetadata> get metadata => metadataPublications;

  /// 控制发布的兼容别名。
  List<Set<SystemMediaControl>> get controls => controlPublications;

  /// 状态发布的兼容别名。
  List<SystemMediaPlaybackState> get states => statePublications;

  /// 远程命令记录的兼容别名。
  List<FakeSystemMediaRemoteCommandRecord> get commands => remoteCommands;

  /// 主动注入或替换一个边界操作失败。
  void injectFailure(
    FakeSystemMediaSessionOperation operation,
    ApplicationFailure failure,
  ) {
    _injectedFailureOverrides[operation] = failure;
    injectedFailures.add(failure);
  }

  @override
  Future<void> initialize() async {
    _ensureNotDisposed('initialize');
    _throwInitializationFailureIfConfigured();
    _initialized = true;
  }

  @override
  Future<void> bind(SystemMediaSessionBinding binding) async {
    _ensureNotDisposed('bind');
    _ensureInitialized('bind');
    _throwOperationFailureIfConfigured(FakeSystemMediaSessionOperation.bind);

    await _cancelActiveBinding();
    _activeBinding = binding;
    bindings.add(binding);
    bindingGenerations.add(binding.generation);
    final subscription = binding.playbackStates.listen((state) {
      if (_disposed || _activeBinding?.generation != binding.generation) {
        return;
      }
      streamedStates.add(state);
    });
    subscriptions.add(subscription);
  }

  @override
  Future<void> unbind({int? generation}) async {
    if (_disposed) {
      return;
    }
    _throwOperationFailureIfConfigured(FakeSystemMediaSessionOperation.unbind);
    final binding = _activeBinding;
    if (binding == null ||
        (generation != null && binding.generation != generation)) {
      return;
    }
    unboundGenerations.add(binding.generation);
    await _cancelActiveBinding();
  }

  @override
  Future<void> publish(ProjectMediaSessionSnapshot snapshot) async {
    _ensureNotDisposed('publish');
    _ensureInitialized('publish');
    _throwOperationFailureIfConfigured(FakeSystemMediaSessionOperation.publish);
    final binding = _activeBinding;
    if (binding == null) {
      throw _recordFailure(
        BackgroundMediaSessionUnavailable(
          platform: platform,
          operation: 'publish',
        ),
      );
    }
    final generation =
        snapshot.bindingGeneration ?? snapshot.playbackState.bindingGeneration;
    if (generation != null && generation != binding.generation) {
      throw _recordFailure(
        BackgroundMediaCommandFailed(
          platform: platform,
          operation: 'publish',
          command: 'publish',
          diagnosticMetadata: <String, String>{
            'expectedGeneration': '${binding.generation}',
            'receivedGeneration': '$generation',
          },
        ),
      );
    }
    publications.add(snapshot);
    metadataPublications.add(snapshot.metadata);
    statePublications.add(snapshot.playbackState);
    controlPublications.add(
      Set<SystemMediaControl>.unmodifiable(snapshot.playbackState.controls),
    );
  }

  @override
  Future<void> dispose() async {
    _disposeAttempts++;
    if (_disposed) {
      return;
    }
    _ensureNotDisposed('dispose');
    _throwOperationFailureIfConfigured(FakeSystemMediaSessionOperation.dispose);
    await _cancelActiveBinding();
    _disposed = true;
    _initialized = false;
    _disposeCount = 1;
  }

  /// 模拟系统收到 play 命令。
  Future<void> remotePlay({int? generation}) => dispatchRemoteCommand(
    FakeSystemMediaRemoteCommand.play,
    generation: generation,
  );

  /// 模拟系统收到 pause 命令。
  Future<void> remotePause({int? generation}) => dispatchRemoteCommand(
    FakeSystemMediaRemoteCommand.pause,
    generation: generation,
  );

  /// 模拟任意当前支持的系统远程命令。
  Future<void> dispatchRemoteCommand(
    FakeSystemMediaRemoteCommand command, {
    int? generation,
  }) async {
    final record = FakeSystemMediaRemoteCommandRecord(
      command: command,
      generation: generation ?? _activeBinding?.generation,
    );
    remoteCommands.add(record);
    try {
      _ensureNotDisposed(command.name);
      _ensureInitialized(command.name);
      final binding = _activeBinding;
      if (binding == null) {
        throw BackgroundMediaSessionUnavailable(
          platform: platform,
          operation: command.name,
        );
      }
      if (generation != null && generation != binding.generation) {
        throw BackgroundMediaCommandFailed(
          platform: platform,
          operation: command.name,
          command: command.name,
          diagnosticMetadata: <String, String>{
            'expectedGeneration': '${binding.generation}',
            'receivedGeneration': '$generation',
          },
        );
      }
      final operation = command == FakeSystemMediaRemoteCommand.play
          ? FakeSystemMediaSessionOperation.play
          : FakeSystemMediaSessionOperation.pause;
      _throwOperationFailureIfConfigured(operation);
      if (command == FakeSystemMediaRemoteCommand.play) {
        await binding.onPlay();
      } else {
        await binding.onPause();
      }
    } catch (error, stackTrace) {
      final failure = error is BackgroundMediaSessionUnavailable
          ? error
          : BackgroundMediaFailureMapper.command(
              error: error,
              stackTrace: stackTrace,
              platform: platform,
              command: command.name,
            );
      record.failure = failure;
      failures.add(failure);
      throw failure;
    }
  }

  /// 使后续调用使用一个新的注入失败，便于测试恢复路径。
  void clearInjectedFailure(FakeSystemMediaSessionOperation operation) {
    _injectedFailureOverrides.remove(operation);
  }

  SystemMediaSessionBinding? _activeBinding;
  final Map<FakeSystemMediaSessionOperation, ApplicationFailure>
  _injectedFailureOverrides =
      <FakeSystemMediaSessionOperation, ApplicationFailure>{};
  bool _initialized = false;
  bool _disposed = false;
  int _disposeCount = 0;
  int _disposeAttempts = 0;
  int _canceledSubscriptionCount = 0;

  ApplicationFailure? _configuredFailure(
    FakeSystemMediaSessionOperation operation,
  ) {
    return _injectedFailureOverrides[operation] ??
        failurePlan.forOperation(operation);
  }

  void _throwInitializationFailureIfConfigured() {
    final failure = _configuredFailure(
      FakeSystemMediaSessionOperation.initialize,
    );
    if (failure == null) {
      return;
    }
    final translated = failure is BackgroundMediaSessionInitializationFailed
        ? failure
        : BackgroundMediaFailureMapper.initialization(
            error: failure,
            stackTrace: StackTrace.current,
            platform: platform,
          );
    failures.add(translated);
    throw translated;
  }

  void _throwOperationFailureIfConfigured(
    FakeSystemMediaSessionOperation operation,
  ) {
    final failure = _configuredFailure(operation);
    if (failure == null) {
      return;
    }
    final translated = failure is BackgroundMediaFailure
        ? failure
        : BackgroundMediaCommandFailed(
            platform: platform,
            operation: operation.name,
            command: operation.name,
            cause: failure,
            stackTrace: StackTrace.current,
          );
    failures.add(translated);
    throw translated;
  }

  ApplicationFailure _recordFailure(ApplicationFailure failure) {
    failures.add(failure);
    return failure;
  }

  void _ensureInitialized(String operation) {
    if (_initialized) {
      return;
    }
    throw _recordFailure(
      BackgroundMediaSessionUnavailable(
        platform: platform,
        operation: operation,
      ),
    );
  }

  void _ensureNotDisposed(String operation) {
    if (!_disposed) {
      return;
    }
    throw _recordFailure(
      BackgroundMediaSessionUnavailable(
        platform: platform,
        operation: operation,
        diagnosticMetadata: const <String, String>{'reason': 'disposed'},
      ),
    );
  }

  Future<void> _cancelActiveBinding() async {
    _activeBinding = null;
    if (subscriptions.length <= _canceledSubscriptionCount) {
      return;
    }
    final subscription = subscriptions[_canceledSubscriptionCount];
    _canceledSubscriptionCount++;
    await subscription.cancel();
  }
}

/// 方便 fake 测试读取最后一次发布的项目元数据。
extension FakeSystemMediaSessionSnapshotAccess on FakeSystemMediaSession {
  /// 最后一次 publish 的快照。
  ProjectMediaSessionSnapshot? get lastPublication =>
      publications.isEmpty ? null : publications.last;

  /// 最后一条显式发布的状态。
  SystemMediaPlaybackState? get lastState =>
      statePublications.isEmpty ? null : statePublications.last;
}
