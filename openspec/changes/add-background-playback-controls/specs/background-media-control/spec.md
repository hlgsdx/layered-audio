## ADDED Requirements

### Requirement: Continue active mobile playback in the background
On a supported iOS or Android device, the system SHALL keep every actively
playing or play-requested-buffering project track eligible to continue when
the application leaves the interactive foreground or the device is locked,
without creating replacement players or changing independently paused tracks.

#### Scenario: Lock an iPhone during a mixed session
- **GIVEN** tracks 1, 2, and 4 are playing and track 3 is individually paused
- **WHEN** the user locks the iPhone
- **THEN** tracks 1, 2, and 4 SHALL continue audible playback
- **AND** track 3 SHALL remain paused
- **AND** the application SHALL retain exactly one live player for each project track

#### Scenario: Background an Android app with active playback
- **GIVEN** a supported Android device has an active four-track mix
- **WHEN** the user switches to another application
- **THEN** the four-track mix SHALL remain eligible for continuous playback through the declared media-playback service
- **AND** the Android media notification SHALL represent the active project session

### Requirement: Publish one project-level system media session
The system SHALL represent the active mix as one media session identified by
the current project, SHALL publish project-level metadata and aggregate
playing/paused state, and SHALL NOT represent simultaneous project tracks as a
queue.

#### Scenario: Publish a four-track project
- **GIVEN** the current project is named `Night Mix` and four tracks have independent positions and durations
- **WHEN** playback first becomes active
- **THEN** the system media item SHALL identify `Night Mix` and Layered Audio
- **AND** it SHALL NOT expose managed file paths
- **AND** it SHALL NOT publish a queue item for each project track

#### Scenario: Project has no common timeline
- **GIVEN** audible tracks have different positions and durations
- **WHEN** system media state is published
- **THEN** the system SHALL omit aggregate duration, position, and seek actions
- **AND** it SHALL NOT manufacture a common playback timeline

### Requirement: Expose only truthful aggregate remote controls
The system media session SHALL expose play and pause based on the active
project's aggregate state and SHALL disable previous, next, skip, seek,
fast-forward, rewind, rating, and queue-browsing commands.

#### Scenario: Lock-screen controls render during playback
- **GIVEN** at least one project track counts as playing
- **WHEN** the lock screen, Control Center, notification, or headset queries available commands
- **THEN** pause SHALL be available
- **AND** previous, next, and seek SHALL be unavailable

#### Scenario: Mixed playback contains one failed track
- **GIVEN** two tracks are audible and one sibling track is failed
- **WHEN** media state is projected
- **THEN** the system session SHALL remain playing
- **AND** the failed track SHALL remain represented only in application diagnostics

### Requirement: Route remote pause through aggregate pause
A system, lock-screen, notification, or headset pause command SHALL execute the
serialized aggregate pause operation, capture only tracks that count as
playing immediately before the command, and preserve unrelated per-track
intent.

#### Scenario: Pause a mixed session from the lock screen
- **GIVEN** tracks 1, 2, and 4 are playing and track 3 is individually paused
- **WHEN** the user presses system pause
- **THEN** the aggregate resume plan SHALL capture only tracks 1, 2, and 4
- **AND** tracks 1, 2, and 4 SHALL pause
- **AND** track 3 SHALL remain individually paused

#### Scenario: One player rejects remote pause
- **GIVEN** three tracks are playing
- **WHEN** system pause succeeds for two players and fails for one
- **THEN** the two successful tracks SHALL remain paused
- **AND** the failed track SHALL expose a structured failure
- **AND** the media-session state SHALL reflect the aggregate state that actually results

### Requirement: Route remote play through typed resume plans
A system, lock-screen, notification, or headset play command SHALL be treated
as an explicit user aggregate-play intent and SHALL delegate to the active
session's existing interruption-first and aggregate resume-plan rules.

#### Scenario: Resume after remote pause
- **GIVEN** remote pause captured tracks 1, 2, and 4 while track 3 was individually paused
- **WHEN** the user presses system play
- **THEN** the system SHALL request play only for eligible tracks 1, 2, and 4
- **AND** track 3 SHALL remain paused
- **AND** the consumed aggregate resume plan SHALL be cleared

#### Scenario: User plays after an ended interruption
- **GIVEN** an interruption ended with an interruption resume plan for tracks 1 and 2
- **WHEN** the user presses system play
- **THEN** the command SHALL count as explicit user action
- **AND** the system SHALL consume the interruption plan before any older aggregate plan
- **AND** it SHALL request play only for still-eligible interrupted tracks

### Requirement: Never auto-resume from interruption or lifecycle
Background enablement, device unlock, application foregrounding, route
restoration, and interruption end SHALL NOT emit a play command. Only an
explicit user play action from the application or a system media control may
resume a paused typed plan.

#### Scenario: Phone interruption ends while the device is locked
- **GIVEN** a phone interruption captured and paused two audible tracks
- **WHEN** the interruption ends while the app remains backgrounded
- **THEN** both tracks SHALL remain paused
- **AND** the interruption resume plan SHALL remain available
- **AND** the system SHALL issue no automatic play command

#### Scenario: Return the app to foreground
- **GIVEN** the active project is paused by aggregate pause
- **WHEN** the application becomes foregrounded
- **THEN** the project SHALL remain paused
- **AND** foregrounding SHALL NOT consume its aggregate resume plan

### Requirement: Serialize remote commands with application commands
Remote media commands, application aggregate commands, interruption events,
and project binding changes SHALL share deterministic serialization or epochs
so an older asynchronous completion cannot override a newer intent or address
a different project.

#### Scenario: Project switches during a slow remote pause
- **GIVEN** a remote pause for project A is awaiting one backend
- **WHEN** the user switches to project B before the old command completes
- **THEN** project A's stale completion SHALL NOT publish state for project B
- **AND** no remote command bound to project A SHALL address a player in project B

#### Scenario: Stop follows remote pause
- **GIVEN** remote pause is still completing
- **WHEN** an in-app aggregate stop becomes the newer command
- **THEN** stopped state and cleared resume plans SHALL remain authoritative
- **AND** the old remote pause completion SHALL NOT recreate a resume plan

### Requirement: Keep media-session and player ownership application-scoped
The application runtime SHALL own the active system media-session binding and
all per-track controllers independently of Widget and foreground Activity
lifecycle, and SHALL create and dispose every project-track player exactly
once per runtime binding.

#### Scenario: Player page leaves the foreground
- **GIVEN** a current project is playing and its player page is mounted
- **WHEN** the application is backgrounded or locked
- **THEN** Widget or Activity visibility changes SHALL NOT dispose the active players
- **AND** the background media handler SHALL delegate to those existing players rather than create another set

#### Scenario: Switch the active project
- **GIVEN** project A owns active players and a published media item
- **WHEN** the application switches to project B
- **THEN** it SHALL reject new project-A remote commands before detaching project A
- **AND** it SHALL checkpoint and dispose project-A runtime resources exactly once
- **AND** it SHALL bind project B under a new command generation

### Requirement: Preserve internal mixing and interruption ownership
The mobile background-media adapter SHALL preserve simultaneous playback of all
eligible project tracks within the application and SHALL leave interruption and
route-loss capture to one coordinator. Cross-application audio mixing is
outside the scope of this change and is not a capability promise. The selected
platform audio session MAY interrupt or replace another application's audio
when required to expose reliable system media controls.

#### Scenario: Initialize background media on iOS
- **GIVEN** all audio and media-session plugins have initialized
- **WHEN** the final iOS audio policy is applied
- **THEN** the session SHALL use the playback category and configuration that
  allows reliable Now Playing, lock-screen, and Control Center controls
- **AND** the session SHALL NOT require `mixWithOthers`
- **AND** background-media initialization SHALL NOT later overwrite that policy

#### Scenario: Mix multiple tracks within the application
- **GIVEN** one, four, or eight project tracks are independently playing
- **WHEN** the final mobile audio policy is applied
- **THEN** all eligible project tracks SHALL remain concurrently audible
- **AND** the system media session SHALL represent the aggregate project playback
- **AND** no behavior involving audio from another application SHALL be required

#### Scenario: Platform cannot express the requested external-audio behavior
- **GIVEN** a platform cannot keep another application's audio active while
  exposing the selected system media controls
- **WHEN** the adapter initializes
- **THEN** platform capabilities SHALL report the actual observed fidelity or
  difference
- **AND** the application SHALL NOT claim cross-application mixing support

#### Scenario: Interruption reaches multiple active players
- **GIVEN** several project tracks are playing
- **WHEN** the platform begins an audio interruption
- **THEN** exactly one application coordinator SHALL capture the audible set and issue interruption pause
- **AND** individual players or the media handler SHALL NOT independently auto-resume

### Requirement: Keep checkpoint writes coarse during background playback
Leaving the foreground SHALL trigger a lifecycle checkpoint without pausing
eligible background audio, and continuing background playback SHALL retain the
existing coarse periodic and semantic checkpoint cadence without per-position
or per-media-state database writes.

#### Scenario: Enter background during four-track playback
- **GIVEN** four tracks have advanced since the last checkpoint
- **WHEN** the application enters the background
- **THEN** the latest sampled positions SHALL be eligible for one batched lifecycle checkpoint
- **AND** all four tracks SHALL remain eligible to continue playing

#### Scenario: Background position streams emit frequently
- **GIVEN** four background players emit position updates multiple times per second
- **WHEN** they play for one minute without a semantic command
- **THEN** persistence SHALL use only the approved coarse batched checkpoints
- **AND** media-session state projection SHALL write no position tick to the database

### Requirement: Degrade safely when background media is unavailable
The system SHALL declare background-playback and system-control capabilities by
platform and initialization result, SHALL translate expected adapter failures
into structured application failures, and SHALL preserve healthy foreground
playback when safe.

#### Scenario: Media-session initialization fails
- **GIVEN** project players load successfully but mobile media-session initialization fails
- **WHEN** project bootstrap completes
- **THEN** the project SHALL remain foreground-controllable
- **AND** background/system-control capability SHALL be unavailable or degraded
- **AND** a structured initialization failure SHALL retain non-sensitive diagnostics

#### Scenario: Unsupported desktop platform starts
- **GIVEN** the application runs on Windows, Linux, macOS, or Web in this change
- **WHEN** platform capabilities are created
- **THEN** mobile background media control SHALL be reported unavailable
- **AND** existing foreground playback behavior SHALL remain unchanged

### Requirement: Configure iOS for audible background playback
The iOS target SHALL declare only the audio background mode required by this
capability and SHALL provide project-level play/pause through the lock screen
and Control Center on a supported physical device.

#### Scenario: Inspect iOS background declarations
- **GIVEN** the iOS application bundle is built
- **WHEN** its background modes are inspected
- **THEN** `UIBackgroundModes` SHALL contain `audio`
- **AND** this change SHALL NOT add background fetch, location, processing, or silent-audio keep-alive behavior

#### Scenario: Verify a physical iPhone
- **GIVEN** a signed build is running a one-, four-, or eight-track project on a recorded physical iPhone and iOS version
- **WHEN** the tester backgrounds and locks the app, then presses Control Center or lock-screen pause and play
- **THEN** audible playback and aggregate resume behavior SHALL match this specification
- **AND** the evidence SHALL record the device, OS, Flutter, Dart, plugin versions, fixtures, and observed failures

### Requirement: Configure Android media playback without assuming validation
The Android target SHALL declare the permissions, foreground media-playback
service, receiver, Activity/engine integration, and project-level media
notification required by the selected adapter, but SHALL remain explicitly
unverified until the physical-device acceptance matrix runs.

#### Scenario: Inspect the Android application manifest
- **GIVEN** the Android application is built for the configured target SDK
- **WHEN** its merged manifest is inspected
- **THEN** it SHALL declare wake-lock and applicable foreground-service media-playback permissions
- **AND** it SHALL declare the media playback service and media-button receiver with required exported and service-type attributes

#### Scenario: Report Android before hardware is available
- **GIVEN** automated tests and an Android build pass but no physical Android acceptance run exists
- **WHEN** platform support is reported
- **THEN** Android background playback SHALL be labeled implemented but unverified
- **AND** no device-specific background, lock, notification, OEM, or interruption behavior SHALL be claimed as passing

#### Scenario: Verify a physical Android device later
- **GIVEN** a recorded physical Android device and OS version become available
- **WHEN** the one/four/eight-track background, lock, notification, interruption, route-loss, and task-lifecycle matrix is executed
- **THEN** only actually observed behaviors SHALL be recorded as passing
- **AND** any platform-policy difference SHALL remain visible in capabilities and release evidence
