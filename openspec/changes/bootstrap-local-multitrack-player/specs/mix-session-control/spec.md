## ADDED Requirements

### Requirement: Compute effective volume in the application
For each track, the session SHALL compute
`masterVolume * trackVolume * muteFactor`, where both volumes are finite values
in `[0.0, 1.0]` and mute factor is `0.0` or `1.0`, and SHALL apply the result to
the individual player.

#### Scenario: Change master volume
- **GIVEN** master volume is `1.0`, track A volume is `0.5`, track B volume is `0.8`, and neither is muted
- **WHEN** master volume changes to `0.25`
- **THEN** track A effective volume SHALL become `0.125`
- **AND** track B effective volume SHALL become `0.2`
- **AND** no true platform master bus SHALL be assumed

#### Scenario: One volume update fails
- **GIVEN** several tracks are active
- **WHEN** applying a master-volume change fails for one player
- **THEN** the other players SHALL retain their successfully updated volumes
- **AND** the failed player SHALL expose a structured playback failure

### Requirement: Play all without a resume plan
When no aggregate resume plan is active, aggregate play SHALL request playback
for every present, playable, non-failed track and SHALL tolerate partial
success.

#### Scenario: Start a ready project
- **GIVEN** four tracks are ready and no resume plan is active
- **WHEN** the user executes aggregate play
- **THEN** the session SHALL request play for all four tracks
- **AND** small backend start-time differences SHALL be permitted

#### Scenario: Start a one-track project
- **GIVEN** one track is ready and no resume plan is active
- **WHEN** the user executes aggregate play
- **THEN** the session SHALL request play for that one track
- **AND** aggregate controls SHALL remain fully functional

#### Scenario: Aggregate play with a failed track
- **GIVEN** three tracks are ready and one is failed
- **WHEN** the user executes aggregate play
- **THEN** the session SHALL request play for the three playable tracks
- **AND** the failed track SHALL remain failed
- **AND** the session SHALL report a degraded or mixed result rather than stop the three

### Requirement: Capture the aggregate pause resume plan
Aggregate pause SHALL atomically capture the identities of tracks that are
playing or buffering with play requested immediately before the command, stamp
an `AggregateResumePlan` with a new session epoch, and pause only those tracks.

#### Scenario: Pause a mixed session
- **GIVEN** tracks 1, 2, and 4 are playing
- **AND** track 3 was individually paused
- **WHEN** the user executes aggregate pause
- **THEN** the `AggregateResumePlan` SHALL contain only tracks 1, 2, and 4
- **AND** the session SHALL pause tracks 1, 2, and 4
- **AND** track 3 SHALL remain individually paused

#### Scenario: Pause is requested while a track buffers
- **GIVEN** a track is buffering with play requested and another is buffering while paused
- **WHEN** the user executes aggregate pause
- **THEN** the plan SHALL include only the buffering track whose play is requested

### Requirement: Resume only the captured tracks
Aggregate play while the session is paused by aggregate pause SHALL consume the
current resume plan and SHALL request play only for planned identities that
still exist and are playable.

#### Scenario: Resume a mixed session
- **GIVEN** aggregate pause captured tracks 1, 2, and 4
- **AND** track 3 remains individually paused
- **WHEN** the user executes aggregate play
- **THEN** the session SHALL request play only for tracks 1, 2, and 4
- **AND** track 3 SHALL remain paused
- **AND** the consumed resume plan SHALL no longer be active

### Requirement: Update typed resume plans for later track changes
While an aggregate or interruption resume plan is active, individual pause,
stop, play, explicit keep-paused, removal, and addition SHALL update or
preserve each applicable plan deterministically instead of reconstructing it
from presentation state.

#### Scenario: Remove a planned track
- **GIVEN** tracks 1, 2, and 4 are in an active typed resume plan
- **WHEN** track 2 is removed
- **THEN** track 2 SHALL be removed from the plan before its player is disposed
- **AND** later aggregate resume SHALL address only tracks 1 and 4

#### Scenario: Individually pause a planned track
- **GIVEN** track 2 is in one or both active typed resume plans
- **WHEN** the user explicitly pauses or stops track 2 before aggregate resume
- **THEN** track 2 SHALL be removed from every applicable plan
- **AND** aggregate resume SHALL respect the newer individual intent

#### Scenario: Add a track while globally paused
- **GIVEN** one or both typed resume plans are active
- **WHEN** a new track is added
- **THEN** the new track SHALL NOT be added to either existing plan
- **AND** later aggregate resume SHALL leave the new track untouched

#### Scenario: Individually play a planned track
- **GIVEN** track 2 is in one or both active typed resume plans
- **WHEN** the user explicitly plays track 2 before aggregate resume
- **THEN** track 2 SHALL play immediately and be removed from both plans
- **AND** later aggregate resume SHALL NOT issue a duplicate play intent for track 2

### Requirement: Stop all tracks
Aggregate stop SHALL address every live player, clear both typed resume plans, and
persist zero for tracks that successfully adopt stop semantics without making a
single player failure fatal to siblings.

#### Scenario: Stop a mixed session
- **GIVEN** some tracks are playing, some paused, and either resume plan may exist
- **WHEN** the user executes aggregate stop
- **THEN** every live player SHALL receive stop
- **AND** both typed resume plans SHALL be cleared
- **AND** successful tracks SHALL expose the approved zero-position stopped state

### Requirement: Derive aggregate state and playing count
The session SHALL derive `idle`, `playing`, `mixed`, `pausedByMaster`,
`pausedByInterruption`, `stopped`, or `degraded` from track snapshots plus
explicit orchestration mode, and SHALL count tracks in playing or
play-requested buffering states as playing.

#### Scenario: Derive mixed state
- **GIVEN** two tracks are playing, one is paused, and one is ready
- **WHEN** aggregate state is evaluated
- **THEN** the session SHALL expose `mixed`
- **AND** the playing count SHALL be two

#### Scenario: All planned tracks are paused by master
- **GIVEN** aggregate pause has captured and paused every previously playing track
- **WHEN** aggregate state is evaluated
- **THEN** the session SHALL expose `pausedByMaster` even though no player is currently playing

#### Scenario: Tracks are paused by system interruption
- **GIVEN** a system interruption captured and paused previously playing tracks
- **WHEN** aggregate state is evaluated
- **THEN** the session SHALL expose `pausedByInterruption`
- **AND** it SHALL retain a distinct interruption resume plan

### Requirement: Serialize aggregate command effects
The session SHALL serialize aggregate commands or stamp them with monotonically
increasing epochs so completion of an older asynchronous command cannot
overwrite a newer intent.

#### Scenario: Slow pause completes after stop
- **GIVEN** aggregate pause is still awaiting one backend
- **WHEN** the user executes aggregate stop and the old pause later completes
- **THEN** the stopped state and cleared resume plan SHALL remain authoritative
- **AND** the stale pause completion SHALL NOT recreate the plan

### Requirement: Keep interruption recovery separate from aggregate pause
System interruption SHALL use an `InterruptionResumePlan` distinct from
`AggregateResumePlan` and distinct from per-track user pause intent. The system
SHALL NOT use one `wasPlaying` boolean for recovery.

#### Scenario: Interruption begins during mixed playback
- **GIVEN** tracks 1 and 2 are playing
- **AND** track 3 was individually paused
- **AND** track 4 is paused by an existing aggregate plan
- **WHEN** a system interruption begins
- **THEN** the interruption plan SHALL contain only tracks 1 and 2
- **AND** the aggregate plan and track 3 user pause intent SHALL remain unchanged
- **AND** tracks 1 and 2 SHALL be paused and checkpointed

### Requirement: Never auto-resume after interruption
When an interruption ends, the session SHALL retain the eligible interruption
set and SHALL NOT automatically emit audible playback. Auto-resume configuration
MAY be added later but its default SHALL remain off.

#### Scenario: Interruption ends
- **GIVEN** an interruption plan contains tracks 1 and 2
- **WHEN** the platform reports the interruption ended
- **THEN** tracks 1 and 2 SHALL remain paused
- **AND** the session SHALL remain `pausedByInterruption`
- **AND** no play command SHALL be issued automatically

### Requirement: Resume only eligible interrupted tracks on user command
User-initiated aggregate play while an interruption plan is active SHALL
consume only interrupted tracks that still exist, are playable, and have not
been individually removed from recovery eligibility.

#### Scenario: User opts one interrupted track out
- **GIVEN** the interruption plan originally contains tracks 1, 2, and 4
- **AND** the user explicitly keeps track 2 paused
- **WHEN** the user later executes aggregate play
- **THEN** the session SHALL request play only for tracks 1 and 4
- **AND** track 2 SHALL remain paused

#### Scenario: Aggregate and interruption plans both exist
- **GIVEN** an interruption plan and an older aggregate plan are both active
- **WHEN** the user executes aggregate play after interruption
- **THEN** the session SHALL consume only the interruption plan
- **AND** the older aggregate plan SHALL require a later explicit aggregate play

### Requirement: Coordinate route changes through session commands
Audio interruption and route-change adapters SHALL express pause/checkpoint
effects through the session state machine and SHALL NOT mutate player or UI
state independently.

#### Scenario: Headphones are disconnected
- **GIVEN** multiple tracks are playing through headphones
- **WHEN** the platform reports a route loss requiring pause
- **THEN** the session SHALL capture the affected playing set in an interruption plan and pause it
- **AND** playback SHALL NOT resume automatically

### Requirement: Mix active project tracks within the application
The MVP audio policy SHALL allow all active project tracks to play concurrently
within the application. Cross-application audio mixing is not a product
guarantee. The policy SHALL be represented as an application value mapped by
each platform adapter, with future exclusive mode permitted and MVP intentional
duck mode absent.

#### Scenario: Configure the default native audio policy
- **GIVEN** a native platform adapter can play multiple application-owned tracks
- **WHEN** the audio session is configured
- **THEN** all active project tracks SHALL remain eligible for concurrent
  playback within the application
- **AND** the adapter SHALL NOT intentionally request ducking

#### Scenario: iOS uses the Now Playing-compatible playback configuration
- **GIVEN** the iOS app exposes lock-screen or Control Center media controls
- **WHEN** its audio-session adapter initializes
- **THEN** it SHALL use the playback configuration required for reliable Now
  Playing controls without requiring `mixWithOthers`
- **AND** the app's independent project tracks SHALL remain concurrently
  audible
- **AND** cross-application audio behavior SHALL remain outside the capability
  guarantee
