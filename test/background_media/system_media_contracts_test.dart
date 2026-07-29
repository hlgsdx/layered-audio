import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/background_media/domain/background_media.dart';
import 'package:layered_audio/features/background_media/infrastructure/fakes/fake_system_media_session.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';

void main() {
  group('plugin-neutral system media contracts', () {
    test('project metadata is immutable and contains no managed locator', () {
      final metadata = ProjectMediaMetadata(
        projectId: ProjectId.parse('project-night'),
        title: 'Night Mix',
        subtitle: '4 条可听轨道',
        audibleTrackCount: 4,
      );

      expect(metadata.mediaId, 'project:project-night');
      expect(metadata.album, '叠声 / Layered Audio');
      expect(metadata.toString(), isNot(contains('/managed/')));
      expect(metadata.toString(), isNot(contains('locator')));
      expect(metadata.copyWith(title: 'Morning Mix').title, 'Morning Mix');
    });

    test('state publishes only supported play/pause controls', () {
      final state = SystemMediaPlaybackState(
        status: SystemMediaPlaybackStatus.playing,
        controls: const <SystemMediaControl>{
          SystemMediaControl.pause,
          SystemMediaControl.previous,
          SystemMediaControl.next,
          SystemMediaControl.seek,
          SystemMediaControl.browse,
        },
      );

      expect(state.controls, {SystemMediaControl.pause});
      expect(state.isPlaying, isTrue);
      expect(state.isPaused, isFalse);
    });

    test(
      'capability defaults distinguish foreground-only and Android evidence',
      () {
        expect(
          PlatformCapabilities
              .desktopForegroundOnly
              .backgroundPlaybackAvailability,
          BackgroundPlaybackAvailability.foregroundOnly,
        );
        expect(
          PlatformCapabilities.webExperimental.systemMediaControlAvailability,
          SystemMediaControlAvailability.foregroundOnly,
        );
        expect(
          PlatformCapabilities
              .androidImplementedButUnverified
              .backgroundPlaybackAvailability,
          BackgroundPlaybackAvailability.implementedButUnverified,
        );
        expect(
          PlatformCapabilities.androidImplementedButUnverified.evidenceStatus,
          PlatformCapabilityEvidenceStatus.unverified,
        );
        expect(
          PlatformCapabilities
              .androidImplementedButUnverified
              .systemMediaControlsImplemented,
          isTrue,
        );
      },
    );
  });

  group('background media failures', () {
    test('diagnostics retain platform and operation but remove path data', () {
      final failure = BackgroundMediaSessionInitializationFailed(
        platform: 'ios',
        operation: 'initialize',
        diagnosticMetadata: const <String, String>{
          'backend': 'test-adapter',
          'filePath': '/private/user/audio.mp3',
          'locator': 'file:///private/user/audio.mp3',
        },
      );

      expect(
        failure.code,
        ApplicationFailureCode.backgroundMediaSessionInitializationFailed,
      );
      expect(failure.platform, 'ios');
      expect(failure.operation, 'initialize');
      expect(failure.diagnosticMetadata['platform'], 'ios');
      expect(failure.diagnosticMetadata['operation'], 'initialize');
      expect(
        failure.diagnosticMetadata,
        containsPair('backend', 'test-adapter'),
      );
      expect(failure.diagnosticMetadata, isNot(contains('filePath')));
      expect(failure.diagnosticMetadata, isNot(contains('locator')));
    });

    test('command mapper preserves a structured command failure', () {
      final failure = BackgroundMediaFailureMapper.command(
        error: StateError('backend failed'),
        stackTrace: StackTrace.current,
        platform: 'android',
        command: 'pause',
      );

      expect(failure, isA<BackgroundMediaCommandFailed>());
      expect(failure.command, 'pause');
      expect(failure.operation, 'pause');
      expect(failure.diagnosticMetadata['platform'], 'android');
    });
  });

  group('fake system media session', () {
    test(
      'records binding generation, publication, remote commands and lifecycle',
      () async {
        final states = StreamController<SystemMediaPlaybackState>.broadcast(
          sync: true,
        );
        final fake = FakeSystemMediaSession(platform: 'test');
        var playCalls = 0;
        var pauseCalls = 0;

        await fake.initialize();
        await fake.bind(
          SystemMediaSessionBinding(
            generation: 7,
            onPlay: () async => playCalls++,
            onPause: () async => pauseCalls++,
            playbackStates: states.stream,
          ),
        );
        states.add(SystemMediaPlaybackState.playing(bindingGeneration: 7));
        await fake.publish(
          ProjectMediaSessionSnapshot(
            metadata: ProjectMediaMetadata(
              projectId: ProjectId.parse('project-test'),
              title: 'Test Mix',
            ),
            playbackState: SystemMediaPlaybackState.playing(
              bindingGeneration: 7,
            ),
            bindingGeneration: 7,
          ),
        );
        await fake.remotePause(generation: 7);
        await fake.remotePlay(generation: 7);

        expect(fake.bindingGenerations, [7]);
        expect(fake.metadataPublications.single.title, 'Test Mix');
        expect(fake.controlPublications.single, {SystemMediaControl.pause});
        expect(fake.statePublications.single.isPlaying, isTrue);
        expect(fake.streamedStates.single.isPlaying, isTrue);
        expect(fake.remoteCommands.map((record) => record.command), [
          FakeSystemMediaRemoteCommand.pause,
          FakeSystemMediaRemoteCommand.play,
        ]);
        expect(playCalls, 1);
        expect(pauseCalls, 1);
        expect(fake.subscriptionCount, 1);
        expect(fake.activeSubscriptionCount, 1);

        await fake.unbind(generation: 7);
        expect(fake.unboundGenerations, [7]);
        expect(fake.canceledSubscriptionCount, 1);
        expect(fake.activeSubscriptionCount, 0);

        await fake.dispose();
        await fake.dispose();
        expect(fake.disposeCount, 1);
        expect(fake.disposeAttemptCount, 2);
        await states.close();
      },
    );

    test(
      'translates injected initialization and remote command failures',
      () async {
        final initializationFailure =
            BackgroundMediaSessionInitializationFailed(
              platform: 'test',
              operation: 'initialize',
            );
        final fake = FakeSystemMediaSession(
          failurePlan: FakeSystemMediaSessionFailurePlan(
            failures: <FakeSystemMediaSessionOperation, ApplicationFailure>{
              FakeSystemMediaSessionOperation.initialize: initializationFailure,
            },
          ),
        );

        await expectLater(
          fake.initialize(),
          throwsA(same(initializationFailure)),
        );
        expect(fake.failures, contains(same(initializationFailure)));

        final commandFake = FakeSystemMediaSession();
        final states = StreamController<SystemMediaPlaybackState>.broadcast();
        await commandFake.initialize();
        await commandFake.bind(
          SystemMediaSessionBinding(
            generation: 1,
            onPlay: () async => throw StateError('play failed'),
            onPause: () async {},
            playbackStates: states.stream,
          ),
        );

        await expectLater(
          commandFake.remotePlay(),
          throwsA(isA<BackgroundMediaCommandFailed>()),
        );
        expect(
          commandFake.remoteCommands.single.failure,
          isA<BackgroundMediaCommandFailed>(),
        );
        await commandFake.dispose();
        await states.close();
      },
    );
  });
}
