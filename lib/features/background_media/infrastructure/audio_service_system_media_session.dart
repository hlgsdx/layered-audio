import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/background_media/domain/system_media_models.dart';
import 'package:layered_audio/features/background_media/domain/system_media_session.dart';

/// The concrete mobile media-session adapter. The rest of the application only
/// sees [SystemMediaSession] and project-level values.
final class AudioServiceSystemMediaSession implements SystemMediaSession {
  AudioServiceSystemMediaSession({required this.platform});

  final String platform;
  _LayeredAudioHandler? _handler;
  StreamSubscription<SystemMediaPlaybackState>? _stateSubscription;
  int? _generation;
  bool _initialized = false;
  bool _disposed = false;

  @override
  Future<void> initialize() async {
    _ensureNotDisposed();
    if (_initialized) {
      return;
    }
    try {
      final handler = await AudioService.init<_LayeredAudioHandler>(
        builder: () => _LayeredAudioHandler(platform: platform),
        config: const AudioServiceConfig(
          androidNotificationChannelId: 'layered_audio.media',
          androidNotificationChannelName: '叠声播放',
          androidNotificationChannelDescription: '叠声项目的后台播放控制',
          androidNotificationOngoing: false,
          androidStopForegroundOnPause: false,
          androidNotificationClickStartsActivity: true,
          androidShowNotificationBadge: false,
        ),
      );
      _handler = handler;
      _initialized = true;
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.initialization(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
      );
    }
  }

  @override
  Future<void> bind(SystemMediaSessionBinding binding) async {
    _ensureInitialized();
    if (_generation == binding.generation) {
      await unbind(generation: binding.generation);
    } else {
      await unbind();
    }

    final handler = _handler!;
    handler.bindCommands(
      onPlay: binding.onPlay,
      onPause: binding.onPause,
      generation: binding.generation,
    );
    _generation = binding.generation;
    _stateSubscription = binding.playbackStates.listen((state) {
      if (_generation == binding.generation) {
        handler.publishState(state);
      }
    });
  }

  @override
  Future<void> unbind({int? generation}) async {
    if (_disposed) {
      return;
    }
    if (generation != null && generation != _generation) {
      return;
    }
    final subscription = _stateSubscription;
    _stateSubscription = null;
    await subscription?.cancel();
    _handler?.clearCommands(generation: _generation);
    _generation = null;
    try {
      _handler?.mediaItem.add(null);
      _handler?.publishState(SystemMediaPlaybackState.idle());
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'unbind',
      );
    }
  }

  @override
  Future<void> publish(ProjectMediaSessionSnapshot snapshot) async {
    _ensureInitialized();
    if (_generation == null ||
        (snapshot.bindingGeneration != null &&
            snapshot.bindingGeneration != _generation)) {
      return;
    }
    try {
      final handler = _handler!;
      if (snapshot.playbackState.status == SystemMediaPlaybackStatus.idle ||
          snapshot.playbackState.status == SystemMediaPlaybackStatus.stopped) {
        handler.mediaItem.add(null);
      } else {
        handler.mediaItem.add(
          MediaItem(
            id: snapshot.metadata.mediaId,
            title: snapshot.metadata.title,
            album: snapshot.metadata.album,
            displaySubtitle: snapshot.metadata.subtitle,
            duration: null,
            playable: true,
          ),
        );
      }
      handler.publishState(snapshot.playbackState);
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'publish',
      );
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _stateSubscription?.cancel();
    _stateSubscription = null;
    _handler?.clearCommands(generation: _generation);
    _generation = null;
    // audio_service owns a process-wide handler and intentionally has no
    // public teardown API. Clearing callbacks prevents post-disposal player
    // mutations while the process is winding down.
    _handler = null;
  }

  void _ensureInitialized() {
    _ensureNotDisposed();
    if (!_initialized || _handler == null) {
      throw BackgroundMediaSessionUnavailable(
        platform: platform,
        operation: 'bind',
      );
    }
  }

  void _ensureNotDisposed() {
    if (_disposed) {
      throw ResourceDisposedFailure(
        diagnosticMetadata: <String, String>{
          'operation': 'background_media_session',
        },
      );
    }
  }
}

final class _LayeredAudioHandler extends BaseAudioHandler {
  _LayeredAudioHandler({required this.platform});

  final String platform;
  Future<void> Function()? _onPlay;
  Future<void> Function()? _onPause;
  int? _generation;

  void bindCommands({
    required Future<void> Function() onPlay,
    required Future<void> Function() onPause,
    required int generation,
  }) {
    _onPlay = onPlay;
    _onPause = onPause;
    _generation = generation;
  }

  void clearCommands({int? generation}) {
    if (generation != null && generation != _generation) {
      return;
    }
    _onPlay = null;
    _onPause = null;
    _generation = null;
  }

  void publishState(SystemMediaPlaybackState state) {
    final controls = <MediaControl>[];
    if (state.controls.contains(SystemMediaControl.pause)) {
      controls.add(MediaControl.pause);
    }
    if (state.controls.contains(SystemMediaControl.play)) {
      controls.add(MediaControl.play);
    }
    playbackState.add(
      playbackState.value.copyWith(
        processingState: switch (state.status) {
          SystemMediaPlaybackStatus.idle ||
          SystemMediaPlaybackStatus.stopped => AudioProcessingState.idle,
          SystemMediaPlaybackStatus.playing ||
          SystemMediaPlaybackStatus.paused => AudioProcessingState.ready,
        },
        playing: state.isPlaying,
        controls: controls,
        systemActions: const <MediaAction>{},
        androidCompactActionIndices: controls.isEmpty ? null : const <int>[0],
        updatePosition: Duration.zero,
        bufferedPosition: Duration.zero,
        speed: 1.0,
      ),
    );
  }

  @override
  Future<void> play() async {
    final callback = _onPlay;
    if (callback == null) {
      return;
    }
    try {
      await callback();
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'play',
      );
    }
  }

  @override
  Future<void> pause() async {
    final callback = _onPause;
    if (callback == null) {
      return;
    }
    try {
      await callback();
    } catch (error, stackTrace) {
      throw BackgroundMediaFailureMapper.command(
        error: error,
        stackTrace: stackTrace,
        platform: platform,
        command: 'pause',
      );
    }
  }
}
