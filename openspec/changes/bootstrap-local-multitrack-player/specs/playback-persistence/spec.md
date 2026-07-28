## ADDED Requirements

### Requirement: Persist critical playback fields relationally
The system SHALL persist projects, `MediaAsset` records, `ProjectTrack`
associations, ordering, master volume, track volume, mute, checkpointed
position, durable completion marker, file metadata, known duration, cleanup
lifecycle, schema version, and migration application version in Drift-backed
storage.

#### Scenario: Persist independent track controls
- **GIVEN** a project has tracks with different volumes, mute states, and positions
- **WHEN** a durable checkpoint commits
- **THEN** each track SHALL retain its own values
- **AND** the project SHALL retain its master volume and ordering

#### Scenario: Persist one shared asset with two project tracks
- **GIVEN** two project tracks reference one media asset
- **WHEN** a durable checkpoint commits
- **THEN** the database SHALL retain one media-asset row and two project-track rows
- **AND** each project track SHALL retain independent playback controls

### Requirement: Restore a project without auto-playing
After restart, the system SHALL restore the last committed project and track
state into fresh runtime controllers and SHALL NOT automatically start audio
for any reason.

#### Scenario: Restart after active playback
- **GIVEN** a project checkpoint records several non-zero track positions
- **WHEN** the application restarts
- **THEN** it SHALL restore those positions, volumes, mute states, order, and metadata
- **AND** tracks SHALL be ready, paused, failed, or loading according to current file/backend results
- **AND** no track SHALL begin audible playback solely because it was playing before termination

### Requirement: Restore the most recently opened project
On a non-empty database, application startup SHALL select the project with the
latest committed `lastOpenedAt`; on an empty database it SHALL create and open
one default project.

#### Scenario: Restart with multiple stored projects
- **GIVEN** projects A and B exist and B has the latest committed `lastOpenedAt`
- **WHEN** the application starts
- **THEN** project B SHALL become the current project
- **AND** the MVP UI SHALL NOT require a project-browser choice

### Requirement: Restore completed position at the end
The system SHALL persist enough information to identify a naturally completed
project track after restart and SHOULD restore it at the media end as completed
without auto-playing.

#### Scenario: Restart after natural completion
- **GIVEN** a project track checkpoint records its duration position and durable completion marker
- **WHEN** the application restores the same compatible media asset
- **THEN** the track SHOULD be positioned at the end in `completed`
- **AND** it SHALL NOT automatically seek to zero or play

#### Scenario: Restored media duration changed
- **GIVEN** a completed marker was stored but the replacement media now has a different shorter duration
- **WHEN** restoration validates the position and duration
- **THEN** the system SHALL clamp the position safely
- **AND** it SHALL clear or recompute an incompatible completion marker rather than display a false completion

### Requirement: Checkpoint positions without write amplification
The system SHALL batch the latest per-track positions on a coarse periodic
interval while playback is active and on semantic/lifecycle events, and SHALL
NOT write for every player position event.

#### Scenario: Position stream emits frequently
- **GIVEN** four position streams emit multiple events per second
- **WHEN** playback continues for one minute without other commands
- **THEN** the database SHALL receive only coarse batched checkpoints according to policy
- **AND** the database SHALL NOT receive one write per position event

#### Scenario: User pauses a track before the next periodic checkpoint
- **GIVEN** a track has advanced since the last periodic checkpoint
- **WHEN** pause succeeds
- **THEN** the system SHALL schedule or perform a semantic checkpoint using the latest known position

### Requirement: Flush durable control changes
Project title, ordering, master volume, track volume, mute, completion marker,
and committed seek changes SHALL be persisted with bounded debounce where
appropriate and flushed on interaction end, project switch, natural
completion, or lifecycle checkpoint.

#### Scenario: Drag a volume slider
- **GIVEN** the user produces many volume values during a drag
- **WHEN** the drag ends
- **THEN** player volume updates MAY have been coalesced
- **AND** the final value SHALL be durably persisted without one database write per pointer event

### Requirement: Clamp restored positions
On restoration, a saved position SHALL be non-negative and SHALL be clamped to
a newly known shorter duration; an invalid stored value SHALL produce
diagnostic recovery rather than a crash.

#### Scenario: File duration changed
- **GIVEN** a saved position is beyond the duration now reported by a replacement file
- **WHEN** the track is restored
- **THEN** the seek target SHALL be clamped to the new valid range
- **AND** the corrected value SHALL be eligible for the next checkpoint

### Requirement: Isolate persistence failure from playback
A checkpoint or control-persistence failure SHALL be reported as a structured
recoverability problem and SHALL NOT automatically stop otherwise healthy
players.

#### Scenario: Periodic checkpoint fails
- **GIVEN** multiple tracks are playing correctly
- **WHEN** the database rejects a checkpoint
- **THEN** playback SHALL continue
- **AND** the session SHALL expose `DatabaseFailure`
- **AND** a later checkpoint SHALL retry the latest state

### Requirement: Version and verify database migrations
Every shipped schema change SHALL increment a schema version, record migration
metadata, preserve projects, media assets, project-track associations, and
asset references unless explicitly specified, and have automated migration
tests from every supported prior schema.

#### Scenario: Open schema version one
- **GIVEN** a valid version-one database
- **WHEN** the same application version opens it
- **THEN** Drift SHALL verify or create the expected tables, constraints, and indices
- **AND** the schema metadata SHALL identify the migration/app version

#### Scenario: Future migration test
- **GIVEN** a generated snapshot of a supported prior schema
- **WHEN** a future migration is applied in a test
- **THEN** the resulting schema SHALL match the current declared schema
- **AND** representative project and track data SHALL remain valid

### Requirement: Recover from missing files independently
Project restoration SHALL create a runtime result for every persisted track and
SHALL represent missing or unreadable files per track without aborting the
whole project.

#### Scenario: Restore project with one missing file
- **GIVEN** a persisted four-track project has one missing managed file
- **WHEN** restoration runs
- **THEN** three tracks SHALL load normally
- **AND** the missing track SHALL expose `AudioFileMissing`
- **AND** project metadata and controls SHALL remain available

### Requirement: Checkpoint before releasing a session
The application SHALL attempt a final batched checkpoint before switching
projects or orderly session disposal, then SHALL dispose runtime resources even
if that checkpoint fails.

#### Scenario: Close a project
- **GIVEN** an active project has uncheckpointed position changes
- **WHEN** the user opens another project
- **THEN** the system SHALL attempt to persist the latest positions and controls
- **AND** it SHALL release all old project players and subscriptions
- **AND** a persistence failure SHALL be reported without retaining leaked players
