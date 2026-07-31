import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/infrastructure/media_failure_mapper.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

/// 将 just_audio 的单播放器实例映射为插件中立的 TrackPlayer 快照。
final class JustAudioTrackPlayer implements TrackPlayer {
  JustAudioTrackPlayer({required this.trackId, AudioPlayer? player})
    : _player = player ?? AudioPlayer(handleInterruptions: false),
      _snapshot = TrackPlaybackSnapshot.idle(trackId) {
    _playerStateSubscription = _player.playerStateStream.listen(
      _handlePlayerState,
      onError: (Object error, StackTrace stackTrace) {
        _emitFailure(_mapFailure(error, stackTrace, operation: 'player_state'));
      },
    );
    _positionSubscription = _player.positionStream.listen((position) {
      _position = _clampPosition(position);
      _emitCurrent();
    });
    _durationSubscription = _player.durationStream.listen(_handleDuration);
    _bufferedPositionSubscription = _player.bufferedPositionStream.listen((
      position,
    ) {
      _bufferedPosition = _clampPosition(position);
      _emitCurrent();
    });
  }

  final ProjectTrackId trackId;
  final AudioPlayer _player;
  final StreamController<TrackPlaybackSnapshot> _snapshotController =
      StreamController<TrackPlaybackSnapshot>.broadcast(sync: true);
  late final StreamSubscription<PlayerState> _playerStateSubscription;
  late final StreamSubscription<Duration> _positionSubscription;
  late final StreamSubscription<Duration?> _durationSubscription;
  late final StreamSubscription<Duration> _bufferedPositionSubscription;

  TrackPlaybackSnapshot _snapshot;
  TrackPlaybackPhase _phase = TrackPlaybackPhase.idle;
  Duration _position = Duration.zero;
  Duration? _duration;
  Duration? _bufferedPosition;
  double _effectiveVolume = 1.0;
  bool _playRequested = false;
  bool _loaded = false;
  bool _disposed = false;
  bool _durationUpdatesEnabled = false;
  int _loadGeneration = 0;
  String? _sourceExtension;
  String? _sourceLocator;

  @override
  Stream<TrackPlaybackSnapshot> get snapshots => _snapshotController.stream;

  @override
  Future<void> load(
    PlayableSource source, {
    Duration initialPosition = Duration.zero,
  }) async {
    _ensureActive();
    validatePlaybackPosition(initialPosition);
    final loadGeneration = ++_loadGeneration;
    _durationUpdatesEnabled = true;
    _phase = TrackPlaybackPhase.loading;
    _playRequested = false;
    _position = initialPosition;
    _duration = null;
    _bufferedPosition = null;
    _loaded = false;
    _sourceLocator = source.locator;
    _sourceExtension = p
        .extension(source.locator)
        .replaceFirst('.', '')
        .toLowerCase();
    _emitCurrent();
    try {
      // Web 只能加载浏览器对象 URL；原生平台继续加载应用托管文件路径。
      final duration = kIsWeb
          ? await _player.setAudioSource(
              AudioSource.uri(Uri.parse(source.locator)),
              initialPosition: initialPosition,
            )
          : await _player.setFilePath(
              source.locator,
              initialPosition: initialPosition,
            );
      if (!_isCurrentLoad(loadGeneration)) {
        return;
      }
      _acceptKnownDuration(duration, emit: false);
      _position = _clampPosition(initialPosition);
      _loaded = true;
      _phase = TrackPlaybackPhase.ready;
      _emitCurrent();
    } catch (error, stackTrace) {
      if (!_isCurrentLoad(loadGeneration)) {
        return;
      }
      _durationUpdatesEnabled = false;
      final failure = _mapFailure(error, stackTrace, operation: 'load');
      _emitFailure(failure);
      throw failure;
    }
  }

  @override
  Future<void> play() async {
    _ensureActive();
    if (!_loaded) {
      throw AudioLoadFailed(
        diagnosticMetadata: const <String, String>{
          'operation': 'play_without_load',
        },
      );
    }
    _playRequested = true;
    _emitCurrent();
    // just_audio 的 play Future 会持续到暂停或自然完成，应用契约只等待
    // 播放请求提交，不把整段播放时间占在此调用上。
    unawaited(_playAndCaptureFailure());
  }

  @override
  Future<void> pause() async {
    _ensureActive();
    try {
      await _player.pause();
      _playRequested = false;
      _phase = TrackPlaybackPhase.paused;
      _emitCurrent();
    } catch (error, stackTrace) {
      final failure = _mapFailure(error, stackTrace, operation: 'pause');
      _emitFailure(failure);
      throw failure;
    }
  }

  @override
  Future<void> stop() async {
    _ensureActive();
    try {
      await _player.stop();
      _playRequested = false;
      _position = Duration.zero;
      _bufferedPosition = Duration.zero;
      _phase = TrackPlaybackPhase.stopped;
      _emitCurrent();
    } catch (error, stackTrace) {
      final failure = _mapFailure(error, stackTrace, operation: 'stop');
      _emitFailure(failure);
      throw failure;
    }
  }

  @override
  Future<void> seek(Duration position) async {
    _ensureActive();
    validatePlaybackPosition(position, duration: _duration);
    try {
      await _player.seek(position);
      _position = _clampPosition(position);
      if (_phase == TrackPlaybackPhase.completed) {
        _phase = TrackPlaybackPhase.paused;
      }
      _playRequested = false;
      _emitCurrent();
    } catch (error, stackTrace) {
      final failure = _mapFailure(error, stackTrace, operation: 'seek');
      _emitFailure(
        AudioSeekFailed(
          cause: failure,
          stackTrace: stackTrace,
          diagnosticMetadata: failure.diagnosticMetadata,
        ),
      );
      throw AudioSeekFailed(
        cause: failure,
        stackTrace: stackTrace,
        diagnosticMetadata: failure.diagnosticMetadata,
      );
    }
  }

  @override
  Future<void> setVolume(double value) async {
    _ensureActive();
    Volume.requireFinite(value);
    if (value < 0 || value > 1) {
      throw ArgumentError.value(
        value,
        'value',
        'Effective volume must be 0..1',
      );
    }
    try {
      await _player.setVolume(value);
      _effectiveVolume = value;
      _emitCurrent();
    } catch (error, stackTrace) {
      final failure = _mapFailure(error, stackTrace, operation: 'set_volume');
      _emitFailure(failure);
      throw failure;
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _durationUpdatesEnabled = false;
    _loadGeneration++;
    await _playerStateSubscription.cancel();
    await _positionSubscription.cancel();
    await _durationSubscription.cancel();
    await _bufferedPositionSubscription.cancel();
    await _player.dispose();
    _phase = TrackPlaybackPhase.disposed;
    _playRequested = false;
    _emitCurrent();
    await _snapshotController.close();
  }

  Future<void> _playAndCaptureFailure() async {
    try {
      await _player.play();
    } catch (error, stackTrace) {
      if (_disposed) {
        return;
      }
      _emitFailure(_mapFailure(error, stackTrace, operation: 'play'));
    }
  }

  void _handlePlayerState(PlayerState state) {
    if (_disposed) {
      return;
    }
    _playRequested = state.playing;
    _phase = switch (state.processingState) {
      ProcessingState.idle =>
        _loaded ? TrackPlaybackPhase.stopped : TrackPlaybackPhase.idle,
      ProcessingState.loading => TrackPlaybackPhase.loading,
      ProcessingState.buffering => TrackPlaybackPhase.buffering,
      ProcessingState.ready =>
        state.playing ? TrackPlaybackPhase.playing : TrackPlaybackPhase.ready,
      ProcessingState.completed => TrackPlaybackPhase.completed,
    };
    if (_phase == TrackPlaybackPhase.completed) {
      _playRequested = false;
      if (_duration != null) {
        _position = _duration!;
      }
    }
    _emitCurrent();
  }

  void _handleDuration(Duration? duration) {
    if (_disposed || !_durationUpdatesEnabled) {
      return;
    }
    _acceptKnownDuration(duration);
  }

  void _acceptKnownDuration(Duration? duration, {bool emit = true}) {
    if (duration == null ||
        duration <= Duration.zero ||
        duration == _duration) {
      return;
    }
    _duration = duration;
    _position = _clampPosition(_position);
    _bufferedPosition = _bufferedPosition == null
        ? null
        : _clampPosition(_bufferedPosition!);
    if (emit) {
      _emitCurrent();
    }
  }

  void _emitCurrent() {
    if (_disposed && _phase != TrackPlaybackPhase.disposed) {
      return;
    }
    _snapshot = TrackPlaybackSnapshot(
      trackId: trackId,
      phase: _phase,
      playRequested: _playRequested,
      position: _clampPosition(_position),
      duration: _duration,
      bufferedPosition: _bufferedPosition == null
          ? null
          : _clampPosition(_bufferedPosition!),
      effectiveVolume: _effectiveVolume,
    );
    if (!_snapshotController.isClosed) {
      _snapshotController.add(_snapshot);
    }
  }

  void _emitFailure(ApplicationFailure failure) {
    if (_disposed) {
      return;
    }
    _phase = TrackPlaybackPhase.failed;
    _playRequested = false;
    _snapshot = TrackPlaybackSnapshot(
      trackId: trackId,
      phase: TrackPlaybackPhase.failed,
      position: _clampPosition(_position),
      duration: _duration,
      bufferedPosition: _bufferedPosition == null
          ? null
          : _clampPosition(_bufferedPosition!),
      effectiveVolume: _effectiveVolume,
      failure: failure,
    );
    _snapshotController.add(_snapshot);
  }

  Duration _clampPosition(Duration position) =>
      clampRestoredPosition(position, duration: _duration);

  bool _isCurrentLoad(int loadGeneration) =>
      !_disposed && loadGeneration == _loadGeneration;

  void _ensureActive() {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
  }

  ApplicationFailure _mapFailure(
    Object error,
    StackTrace stackTrace, {
    required String operation,
  }) {
    final mapped = MediaFailureMapper.mapBackendLoadFailure(
      error,
      stackTrace,
      operation: operation,
      extension: _sourceExtension,
      managedLocator: _sourceLocator,
    );
    if (mapped.diagnosticMetadata.containsKey('backend')) {
      return mapped;
    }
    return _withBackendMetadata(mapped, error);
  }

  ApplicationFailure _withBackendMetadata(
    ApplicationFailure failure,
    Object error,
  ) {
    final metadata = <String, String>{
      ...failure.diagnosticMetadata,
      'backend': 'just_audio',
      if (error is PlayerException) ...<String, String>{
        'backendCode': error.code.toString(),
        if (error.message != null) 'backendMessage': error.message!,
      },
    };
    return switch (failure) {
      UnsupportedAudioFormat() => UnsupportedAudioFormat(
        userMessage: failure.userMessage,
        diagnosticMetadata: metadata,
        cause: failure.cause,
        stackTrace: failure.stackTrace,
      ),
      AudioFileMissing() => AudioFileMissing(
        userMessage: failure.userMessage,
        diagnosticMetadata: metadata,
        cause: failure.cause,
        stackTrace: failure.stackTrace,
      ),
      AudioLoadFailed() => AudioLoadFailed(
        userMessage: failure.userMessage,
        diagnosticMetadata: metadata,
        cause: failure.cause,
        stackTrace: failure.stackTrace,
      ),
      AudioPlaybackFailed() => AudioPlaybackFailed(
        userMessage: failure.userMessage,
        diagnosticMetadata: metadata,
        cause: failure.cause,
        stackTrace: failure.stackTrace,
      ),
      _ => failure,
    };
  }
}

/// 每个 ProjectTrack 创建一个独立的 just_audio 实例，不向应用层暴露插件对象。
final class JustAudioTrackPlayerFactory implements TrackPlayerFactory {
  const JustAudioTrackPlayerFactory();

  @override
  TrackPlayer create(ProjectTrackId trackId) =>
      JustAudioTrackPlayer(trackId: trackId);
}
