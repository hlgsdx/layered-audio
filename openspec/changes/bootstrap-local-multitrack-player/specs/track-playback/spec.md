## ADDED Requirements

### Requirement: Hide the concrete player backend
Domain and application code SHALL control playback only through
`TrackPlayer`, `TrackPlayerFactory`, `PlayableSource`, and
`TrackPlaybackSnapshot`, and SHALL NOT import concrete player-plugin types.

#### Scenario: Substitute a fake player
- **GIVEN** a controller test provides `FakeTrackPlayerFactory`
- **WHEN** a track controller is created
- **THEN** all playback behavior SHALL execute without a real audio device
- **AND** the test SHALL observe the same application-level snapshots and failures

### Requirement: Own one independent player per active track
Each active track SHALL own one independent player capable of overlapping with
sibling players, and a track's transport or seek command SHALL affect only that
track unless initiated by an aggregate session command.

#### Scenario: Play and seek one track
- **GIVEN** tracks 1 and 2 are loaded and track 2 is playing
- **WHEN** the user plays track 1 and seeks track 1
- **THEN** track 1 SHALL play from its requested position
- **AND** track 2 SHALL continue from its own independent position

#### Scenario: One active track needs no sibling
- **GIVEN** a project contains one ready project track
- **WHEN** its controller requests play
- **THEN** the single player SHALL operate normally
- **AND** no multi-player precondition SHALL block it

#### Scenario: Eight active project tracks
- **GIVEN** a project contains eight ready project tracks
- **WHEN** the session creates their runtime controllers
- **THEN** each project track SHALL receive an independent player and state stream
- **AND** the factory contract SHALL NOT encode eight as a maximum

### Requirement: Expose explicit playback phases
Each track SHALL expose `idle`, `loading`, `ready`, `buffering`, `playing`,
`paused`, `completed`, `stopped`, `failed`, and `disposed` application phases
with a separate play-requested intent where needed.

#### Scenario: Load a valid source
- **GIVEN** a player has no source
- **WHEN** a valid managed local source is loaded
- **THEN** its snapshots SHALL transition through loading to ready
- **AND** a known backend duration SHALL be exposed for that track only

#### Scenario: Buffer while play is requested
- **GIVEN** a track is playing
- **WHEN** its backend temporarily buffers
- **THEN** the snapshot SHALL expose buffering with play requested
- **AND** aggregate logic SHALL distinguish it from buffering while paused

### Requirement: Preserve natural completion at the media end
When playback reaches the natural end, the track SHALL enter `completed`, SHALL
retain position at the media duration, and SHALL NOT automatically seek to
zero.

#### Scenario: Track reaches its natural end
- **GIVEN** a playing track has a known duration
- **WHEN** the backend reports natural completion
- **THEN** the track SHALL enter `completed`
- **AND** its position SHALL remain at the duration
- **AND** the controller SHALL NOT issue an automatic zero seek

### Requirement: Replay a completed track from zero
An individual or aggregate play intent that includes a completed track SHALL
seek that track to zero before requesting playback.

#### Scenario: Individually replay a completed track
- **GIVEN** a track is completed at its duration
- **WHEN** the user plays that track
- **THEN** the controller SHALL successfully seek it to zero before issuing play
- **AND** the track SHALL leave `completed` and begin from zero

#### Scenario: Zero seek fails before replay
- **GIVEN** a completed track receives a play intent
- **WHEN** its backend rejects the required seek to zero
- **THEN** the track SHALL expose `AudioSeekFailed`
- **AND** the controller SHALL NOT issue play from the end

### Requirement: Leave completed after a manual seek
A successful manual seek from the media end to another valid position SHALL
clear the completed state.

#### Scenario: Seek away from the end
- **GIVEN** a track is completed at its duration
- **WHEN** the user successfully seeks to a position before the end
- **THEN** the track SHALL leave `completed`
- **AND** the new position SHALL be eligible for checkpoint persistence

### Requirement: Control an individual track
For every non-disposed track, the system SHALL support load/reload, play, pause,
stop, seek, current position, duration, track volume, mute, error inspection,
and removal subject to the track's valid state transitions.

#### Scenario: Pause and resume one track
- **GIVEN** a track is playing
- **WHEN** the user pauses and later plays that track
- **THEN** it SHALL retain its independent position across the pause
- **AND** sibling player states SHALL remain unchanged

#### Scenario: Stop one track
- **GIVEN** a track is playing at a non-zero position
- **WHEN** the user stops that track
- **THEN** the track SHALL cease playback and adopt the approved zero-position stop semantics
- **AND** siblings SHALL remain unchanged

### Requirement: Validate seek operations
The controller SHALL reject negative seek targets, clamp or reject targets past
a known duration according to one documented rule, and expose
`AudioSeekFailed` when the backend cannot seek.

#### Scenario: Seek within a known duration
- **GIVEN** a ready track has duration ten minutes
- **WHEN** the user seeks to five minutes
- **THEN** the controller SHALL request that position from only that track
- **AND** the next stable snapshot SHALL reflect the resulting backend position

#### Scenario: Backend seek fails
- **GIVEN** a track is otherwise playable
- **WHEN** its backend rejects a valid seek
- **THEN** that track SHALL expose `AudioSeekFailed` with diagnostics
- **AND** sibling tracks SHALL continue unaffected

### Requirement: Apply track volume and mute
Track volume SHALL be finite and clamped to `[0.0, 1.0]`; mute SHALL set
effective volume to zero without overwriting the stored track-volume value.

#### Scenario: Toggle mute
- **GIVEN** track volume is `0.65` and master volume is `0.8`
- **WHEN** the user mutes then unmutes the track
- **THEN** the effective volume SHALL change from `0.52` to `0.0` and back to `0.52`
- **AND** stored track volume SHALL remain `0.65`

### Requirement: Isolate load and playback failures
A load, decode, playback, or seek failure in one player SHALL be represented as
a structured track failure and SHALL NOT stop, dispose, or corrupt sibling
players.

#### Scenario: One of four tracks fails to load
- **GIVEN** four tracks are loading and three files are valid
- **WHEN** the fourth backend reports a decode error
- **THEN** the fourth track SHALL enter failed state with an application failure
- **AND** the other three tracks SHALL remain independently controllable

### Requirement: Reload a failed track
The system SHALL allow a failed track to retry its current managed source or a
replacement import without creating duplicate live players or subscriptions.

#### Scenario: Retry after replacing a missing file
- **GIVEN** a track failed with `AudioFileMissing`
- **WHEN** the user supplies a valid replacement and reloads it
- **THEN** the old runtime player SHALL be stopped and disposed
- **AND** exactly one new player SHALL load the replacement
- **AND** the track SHALL retain its stable track identity

### Requirement: Dispose track resources exactly once
Removing a track, closing its project, or destroying its owning session SHALL
cancel all player subscriptions and dispose the player exactly once.

#### Scenario: Remove a playing track
- **GIVEN** a track is playing and has active subscriptions
- **WHEN** the user removes it
- **THEN** the controller SHALL stop or dispose its backend
- **AND** all subscriptions SHALL be cancelled
- **AND** later backend events SHALL NOT mutate session state

### Requirement: Keep per-track time independent
Every track SHALL expose its own position and optional duration, and playback
logic SHALL NOT manufacture a common progress, duration, or sample-aligned
timeline.

#### Scenario: Tracks have different durations and positions
- **GIVEN** two tracks have different durations and independent positions
- **WHEN** the session presents their progress
- **THEN** each track SHALL display its own values
- **AND** no aggregate progress value SHALL be derived

### Requirement: Gate the Windows backend on Windows 10 and 11 x64
The MVP Windows playback backend and native dependencies SHALL target Windows
10 and Windows 11 x64. Windows ARM64 SHALL remain outside MVP acceptance, and
domain/application contracts SHALL NOT encode an x64-only assumption that
unnecessarily prevents a future ARM64 adapter.

#### Scenario: Validate Windows x64 playback
- **GIVEN** a Windows 10 or Windows 11 x64 host and the selected backend
- **WHEN** the approved one/four/eight-player matrix is executed
- **THEN** only actually executed architecture/backend results SHALL be recorded as passing
- **AND** the evidence SHALL identify Windows version and x64 architecture

#### Scenario: Report Windows ARM64 status
- **GIVEN** Windows ARM64 has not been executed for the MVP
- **WHEN** platform support is reported
- **THEN** the system documentation SHALL mark ARM64 unverified and out of scope
- **AND** plugin-neutral player contracts SHALL remain reusable by a future ARM64 backend
