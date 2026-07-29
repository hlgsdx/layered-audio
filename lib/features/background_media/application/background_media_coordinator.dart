import 'dart:async';

import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/features/background_media/domain/system_media_models.dart';
import 'package:layered_audio/features/background_media/domain/system_media_session.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';

/// Result of a remote aggregate command, including deterministic generation
/// rejection. The plugin-neutral adapter receives only the void callbacks from
/// [SystemMediaSessionBinding]; application callers can inspect this result.
enum BackgroundMediaCommandStatus {
  applied,
  rejectedStaleGeneration,
  rejectedUnbound,
  rejectedInactive,
  staleCompletion,
}

final class BackgroundMediaCommandResult {
  const BackgroundMediaCommandResult({
    required this.status,
    this.sessionResult,
  });

  const BackgroundMediaCommandResult.applied(SessionCommandResult result)
    : this(status: BackgroundMediaCommandStatus.applied, sessionResult: result);

  const BackgroundMediaCommandResult.rejected(
    BackgroundMediaCommandStatus status,
  ) : this(status: status);

  final BackgroundMediaCommandStatus status;
  final SessionCommandResult? sessionResult;

  bool get accepted => status == BackgroundMediaCommandStatus.applied;

  bool get hasFailure => sessionResult?.hasFailure ?? false;

  bool get isPartialSuccess => sessionResult?.isPartialSuccess ?? false;
}

/// Owns one generation-bound project/session projection and its remote hooks.
///
/// [MixSessionController] remains the serialization and typed resume-plan
/// owner. This coordinator serializes media-session lifecycle/publication work,
/// checks the binding generation before and after controller calls, and never
/// calls an individual track controller.
final class BackgroundMediaCoordinator {
  BackgroundMediaCoordinator({required SystemMediaSession mediaSession})
    : _mediaSession = mediaSession;

  final SystemMediaSession _mediaSession;
  Future<void> _commandTail = Future<void>.value();
  final List<_BackgroundMediaBinding> _retiringBindings =
      <_BackgroundMediaBinding>[];
  _BackgroundMediaBinding? _activeBinding;
  int _nextGeneration = 0;
  int _bindingRequest = 0;
  bool _disposed = false;

  int? get activeGeneration => _activeBinding?.generation;

  bool get isBound => _activeBinding != null;

  /// Binds exactly one project/session. A new request immediately invalidates
  /// callbacks from the old generation, even while its backend command drains.
  Future<void> bindProject({
    required MixProject project,
    required MixSessionController session,
  }) async {
    _ensureActive();
    if (session.state.projectId != project.id) {
      throw ArgumentError.value(
        session.state.projectId,
        'session',
        'Session project does not match project metadata',
      );
    }

    final request = ++_bindingRequest;
    final generation = ++_nextGeneration;
    _retireActiveBinding();

    await _serialize(() async {
      await _detachRetiringBindings();
      if (_disposed || request != _bindingRequest) {
        return;
      }

      final binding = _BackgroundMediaBinding(
        generation: generation,
        project: project,
        session: session,
        coordinator: this,
      );
      _activeBinding = binding;
      try {
        await _mediaSession.bind(binding.publicBinding);
        binding.isBound = true;
        if (!_isCurrent(binding)) {
          _retireBinding(binding);
          await _detachRetiringBindings();
          return;
        }

        binding.subscription = session.states.listen(
          (state) => _handleState(binding, state),
        );
        binding.latestState = session.state;
        await _publishState(binding, session.state);
      } catch (_) {
        if (identical(_activeBinding, binding)) {
          _activeBinding = null;
        }
        rethrow;
      }
    });
  }

  /// Handles a remote play callback from a particular media-session binding.
  Future<BackgroundMediaCommandResult> remotePlay({required int generation}) {
    return _remoteCommand(generation: generation, play: true);
  }

  /// Handles a remote pause callback from a particular media-session binding.
  Future<BackgroundMediaCommandResult> remotePause({required int generation}) {
    return _remoteCommand(generation: generation, play: false);
  }

  /// Invalidates the active project and unpublishes its item.
  Future<void> unbind({int? generation}) async {
    _ensureActive();
    final active = _activeBinding;
    if (active == null ||
        (generation != null && generation != active.generation)) {
      return;
    }
    ++_bindingRequest;
    _retireActiveBinding();
    await _serialize(_detachRetiringBindings);
  }

  /// Detaches system state before the adapter is disposed.
  Future<void> shutdown() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    ++_bindingRequest;
    _retireActiveBinding();
    await _serialize(() async {
      await _detachRetiringBindings();
      await _mediaSession.dispose();
    });
  }

  Future<void> dispose() => shutdown();

  /// Waits for queued state projections/lifecycle operations in tests and
  /// application shutdown code without exposing the internal command tail.
  Future<void> flush() => _commandTail;

  Future<BackgroundMediaCommandResult> _remoteCommand({
    required int generation,
    required bool play,
  }) {
    final active = _activeBinding;
    if (_disposed || active == null) {
      return Future<BackgroundMediaCommandResult>.value(
        const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedUnbound,
        ),
      );
    }
    if (active.generation != generation) {
      return Future<BackgroundMediaCommandResult>.value(
        const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedStaleGeneration,
        ),
      );
    }

    return _serialize(() async {
      if (!_isCurrent(active)) {
        return const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedStaleGeneration,
        );
      }

      final state = active.session.state;
      if (!active.mediaItemActive || !_canAcceptRemoteCommand(state)) {
        active.mediaItemActive = false;
        await _publishState(active, state);
        return const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.rejectedInactive,
        );
      }

      final result = play
          ? await active.session.playAll()
          : await active.session.pauseAll();
      if (!_isCurrent(active)) {
        return const BackgroundMediaCommandResult.rejected(
          BackgroundMediaCommandStatus.staleCompletion,
        );
      }
      active.latestState = active.session.state;
      await _publishState(active, active.latestState!);
      return BackgroundMediaCommandResult.applied(result);
    });
  }

  /// Adapter callbacks are intentionally void. A stale or inactive system
  /// callback is safely ignored; application tests can call remotePlay/pause
  /// directly when they need the structured rejection result.
  Future<void> _remoteCallback({
    required int generation,
    required bool play,
  }) async {
    await (play
        ? remotePlay(generation: generation)
        : remotePause(generation: generation));
  }

  void _handleState(_BackgroundMediaBinding binding, MixSessionState state) {
    if (!_isCurrent(binding)) {
      return;
    }
    binding.latestState = state;
    if (_shouldClear(state)) {
      binding.mediaItemActive = false;
    } else if (!binding.mediaItemActive && state.playingCount > 0) {
      // A successful individual UI play or aggregate UI play is visible only
      // through this state stream, so it is the activation source of truth.
      binding.mediaItemActive = true;
    }
    unawaited(
      _serialize(() async {
        if (!_isCurrent(binding)) {
          return;
        }
        final latest = binding.latestState ?? binding.session.state;
        await _publishState(binding, latest);
      }),
    );
  }

  Future<void> _publishState(
    _BackgroundMediaBinding binding,
    MixSessionState state,
  ) async {
    if (!_isCurrent(binding)) {
      return;
    }
    final snapshot = _snapshotFor(binding, state);
    if (snapshot == binding.lastSnapshot) {
      return;
    }
    await _mediaSession.publish(snapshot);
    if (_isCurrent(binding)) {
      binding.lastSnapshot = snapshot;
    }
  }

  ProjectMediaSessionSnapshot _snapshotFor(
    _BackgroundMediaBinding binding,
    MixSessionState state,
  ) {
    final hasFailure = state.trackStates.values.any(
      (track) => track.snapshot.phase == TrackPlaybackPhase.failed,
    );
    final audibleTrackCount = state.playingCount;
    final inactive = !binding.mediaItemActive || _shouldClear(state);
    final status = inactive
        ? SystemMediaPlaybackStatus.idle
        : audibleTrackCount > 0
        ? SystemMediaPlaybackStatus.playing
        : SystemMediaPlaybackStatus.paused;
    final controls = inactive
        ? const <SystemMediaControl>{}
        : <SystemMediaControl>{
            if (audibleTrackCount > 0)
              SystemMediaControl.pause
            else
              SystemMediaControl.play,
          };
    return ProjectMediaSessionSnapshot(
      metadata: ProjectMediaMetadata(
        projectId: binding.project.id,
        title: binding.project.title,
        subtitle: audibleTrackCount > 0 ? '$audibleTrackCount 条音轨' : null,
        audibleTrackCount: audibleTrackCount,
      ),
      playbackState: SystemMediaPlaybackState(
        status: status,
        controls: controls,
        degraded: hasFailure && audibleTrackCount > 0,
        bindingGeneration: binding.generation,
      ),
      bindingGeneration: binding.generation,
    );
  }

  bool _canAcceptRemoteCommand(MixSessionState state) {
    return !_shouldClear(state) && _hasPlayableTrack(state);
  }

  bool _shouldClear(MixSessionState state) {
    return state.transportMode == AggregateTransportMode.stopped ||
        !_hasPlayableTrack(state);
  }

  bool _hasPlayableTrack(MixSessionState state) {
    return state.trackStates.values.any(
      (track) =>
          track.snapshot.phase != TrackPlaybackPhase.failed &&
          track.snapshot.phase != TrackPlaybackPhase.disposed,
    );
  }

  bool _isCurrent(_BackgroundMediaBinding binding) {
    return !_disposed && identical(_activeBinding, binding);
  }

  void _retireActiveBinding() {
    final active = _activeBinding;
    _activeBinding = null;
    if (active != null) {
      _retireBinding(active);
    }
  }

  void _retireBinding(_BackgroundMediaBinding binding) {
    if (!_retiringBindings.contains(binding)) {
      _retiringBindings.add(binding);
    }
  }

  Future<void> _detachRetiringBindings() async {
    while (_retiringBindings.isNotEmpty) {
      final binding = _retiringBindings.removeAt(0);
      await binding.subscription?.cancel();
      if (!binding.isBound) {
        continue;
      }
      await _mediaSession.publish(
        ProjectMediaSessionSnapshot(
          metadata: ProjectMediaMetadata(
            projectId: binding.project.id,
            title: binding.project.title,
          ),
          playbackState: SystemMediaPlaybackState.idle(
            bindingGeneration: binding.generation,
          ),
          bindingGeneration: binding.generation,
        ),
      );
      await _mediaSession.unbind(generation: binding.generation);
    }
  }

  Future<T> _serialize<T>(Future<T> Function() action) {
    final next = _commandTail.then((_) => action());
    _commandTail = next.then<void>(
      (_) {},
      onError: (Object error, StackTrace stackTrace) {},
    );
    return next;
  }

  void _ensureActive() {
    if (_disposed) {
      throw ResourceDisposedFailure();
    }
  }
}

final class _BackgroundMediaBinding {
  _BackgroundMediaBinding({
    required this.generation,
    required this.project,
    required this.session,
    required this.coordinator,
  });

  final int generation;
  final MixProject project;
  final MixSessionController session;
  final BackgroundMediaCoordinator coordinator;
  late final SystemMediaSessionBinding publicBinding =
      SystemMediaSessionBinding(
        generation: generation,
        onPlay: () =>
            coordinator._remoteCallback(generation: generation, play: true),
        onPause: () =>
            coordinator._remoteCallback(generation: generation, play: false),
        playbackStates: session.states.map(
          (state) => _stateForBinding(state, generation),
        ),
      );

  StreamSubscription<MixSessionState>? subscription;
  MixSessionState? latestState;
  ProjectMediaSessionSnapshot? lastSnapshot;
  bool mediaItemActive = false;
  bool isBound = false;

  static SystemMediaPlaybackState _stateForBinding(
    MixSessionState state,
    int generation,
  ) {
    final count = state.playingCount;
    final hasFailure = state.trackStates.values.any(
      (track) => track.snapshot.phase == TrackPlaybackPhase.failed,
    );
    return SystemMediaPlaybackState(
      status: count > 0
          ? SystemMediaPlaybackStatus.playing
          : SystemMediaPlaybackStatus.paused,
      controls: count > 0
          ? const <SystemMediaControl>{SystemMediaControl.pause}
          : const <SystemMediaControl>{SystemMediaControl.play},
      degraded: hasFailure && count > 0,
      bindingGeneration: generation,
    );
  }
}
