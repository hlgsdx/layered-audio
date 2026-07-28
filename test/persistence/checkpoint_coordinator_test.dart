import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/checkpoint_coordinator.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  // 高频位置事件只改变内存，fake sink 用写入次数验证 checkpoint 边界。
  test('batches positions and flushes semantic events', () async {
    final clock = FakeClock(DateTime.utc(2026, 1, 1));
    final sink = RecordingCheckpointSink();
    final coordinator = CheckpointCoordinator(clock: clock, sink: sink);
    final trackId = ProjectTrackId.parse('track-a');
    final checkpoint = _checkpoint(const Duration(seconds: 1));

    coordinator.record(trackId, checkpoint);
    await coordinator.onPeriodicTick();
    expect(sink.writeCount, 0);

    coordinator.record(trackId, _checkpoint(const Duration(seconds: 2)));
    clock.advance(const Duration(seconds: 5));
    await coordinator.onPeriodicTick();
    expect(sink.writeCount, 0);
    clock.advance(const Duration(seconds: 10));
    await coordinator.onPeriodicTick();
    expect(sink.writeCount, 1);
    coordinator.record(trackId, _checkpoint(const Duration(seconds: 3)));
    await coordinator.onSemanticEvent();
    expect(sink.writeCount, 2);
    expect(sink.lastBatch.single.key, trackId);
  });

  test('failed writes retain the latest state for retry', () async {
    final clock = FakeClock(DateTime.utc(2026, 1, 1));
    final sink = RecordingCheckpointSink()..failNext = true;
    final coordinator = CheckpointCoordinator(clock: clock, sink: sink);
    final trackId = ProjectTrackId.parse('track-a');
    coordinator.record(trackId, _checkpoint(Duration.zero));

    await expectLater(coordinator.flush(), throwsA(isA<DatabaseFailure>()));
    expect(coordinator.pendingCount, 1);
    await coordinator.flush();
    expect(sink.writeCount, 2);
  });

  test('batches master volume with track checkpoints', () async {
    final clock = FakeClock(DateTime.utc(2026, 1, 1));
    var masterWriteCount = 0;
    final coordinator = CheckpointCoordinator(
      clock: clock,
      sink: RecordingCheckpointSink(),
      persistMasterVolume: (_) async {
        masterWriteCount++;
      },
    );

    coordinator.recordMasterVolume(Volume(0.4));
    coordinator.scheduleControlFlush();
    await coordinator.onPeriodicTick();
    expect(masterWriteCount, 0);
    clock.advance(const Duration(seconds: 15));
    await coordinator.onPeriodicTick();
    expect(masterWriteCount, 1);
  });
}

TrackCheckpoint _checkpoint(Duration position) {
  return TrackCheckpoint(
    position: position,
    volume: Volume.full,
    muted: false,
    completed: false,
  );
}

final class RecordingCheckpointSink implements CheckpointSink {
  int writeCount = 0;
  bool failNext = false;
  List<MapEntry<ProjectTrackId, TrackCheckpoint>> lastBatch =
      const <MapEntry<ProjectTrackId, TrackCheckpoint>>[];

  @override
  Future<void> persist(Map<ProjectTrackId, TrackCheckpoint> checkpoints) async {
    writeCount++;
    if (failNext) {
      failNext = false;
      throw StateError('injected checkpoint failure');
    }
    lastBatch = checkpoints.entries.toList(growable: false);
  }
}
