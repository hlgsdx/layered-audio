## ADDED Requirements

### Requirement: Preserve the mobile information hierarchy
The mobile player SHALL present the project title/settings entry, aggregate
playing count, aggregate play/pause, an ordered vertical track-card collection,
and a persistent aggregate control surface.

#### Scenario: Display an active mobile project
- **GIVEN** a project contains four tracks in mixed playback states
- **WHEN** the mobile player is shown
- **THEN** the user SHALL be able to see project context, playing count, each ordered track, and aggregate controls without navigating to settings

#### Scenario: Display a one-track project
- **GIVEN** the current project contains one track
- **WHEN** the mobile player is shown
- **THEN** the single track card and all aggregate controls SHALL remain usable
- **AND** the UI SHALL NOT require multiple tracks

### Requirement: Expose complete track-card state
Each track card SHALL present track identity/order, title, available format
metadata, independent position and duration, volume/mute, play/pause, loading or
error state, and access to reload and remove actions.

#### Scenario: Render a failed track card
- **GIVEN** a track failed because its managed file is missing
- **WHEN** its card is rendered
- **THEN** the card SHALL show a user-understandable missing-file message
- **AND** diagnostics SHALL remain available
- **AND** reload/re-import and remove actions SHALL be reachable

#### Scenario: Render unknown duration
- **GIVEN** a track position exists but duration is unknown
- **WHEN** its card is rendered
- **THEN** the card SHALL avoid a misleading determinate progress fraction
- **AND** it SHALL NOT invent a total time

#### Scenario: Render a completed track
- **GIVEN** a track is completed at its duration
- **WHEN** its card is rendered
- **THEN** the card SHALL show completed state and the position at the end
- **AND** its play action SHALL communicate replay from the beginning

### Requirement: Keep master volume directly accessible
Master volume SHALL be reachable from the primary player surface on mobile and
desktop and SHALL NOT require opening the settings page.

#### Scenario: Adjust master volume on mobile
- **GIVEN** the player page is open
- **WHEN** the user accesses the persistent aggregate control surface
- **THEN** a labeled master-volume control SHALL be available
- **AND** its final change SHALL be sent to the session controller

### Requirement: Use multi-track aggregate controls
The primary aggregate surface SHALL expose play/resume, pause, and stop
semantics appropriate to a mix and SHALL NOT use misleading previous/next-track
controls as primary transport actions.

#### Scenario: Session is in a mixed state
- **GIVEN** some tracks are playing and others are individually paused
- **WHEN** aggregate controls are rendered
- **THEN** the UI SHALL communicate the mixed state and playing count
- **AND** aggregate pause/play SHALL delegate to the explicit session state machine

### Requirement: Maintain width-independent player usability
Across narrow and wide viewport widths, the application SHALL preserve the
current project's player/session state and required interaction capabilities.
The bootstrap requirement is layout-neutral: it SHALL NOT require or prohibit a
sidebar, split view, multi-region shell, card density, maximum content width,
or a particular stretching strategy; a later Presentation change owns those
visual and layout choices.

#### Scenario: Resize an open project
- **GIVEN** the player is showing an open project
- **WHEN** the viewport changes between narrow and wide constraints
- **THEN** players SHALL NOT be recreated
- **AND** tracks, local slider drag state, and session state SHALL NOT reset or
  be lost
- **AND** the resize SHALL NOT branch Domain, Application, persistence, import,
  playback, or aggregate/interruption-resume behavior

#### Scenario: Use a wide viewport
- **GIVEN** the player is rendered on a tablet, desktop, or wide-Web viewport
- **WHEN** the user uses pointer or keyboard interaction
- **THEN** track controls, aggregate controls, keyboard focus, accessible
  reorder, filename overflow inspection, and semantic labels SHALL remain
  reachable and usable
- **AND** essential controls SHALL NOT overlap or become inoperable merely
  because the viewport is wide

### Requirement: Present only the current project in the MVP
The MVP UI SHALL automatically present the current/default project, SHALL allow
renaming it, and SHALL NOT expose a full project browser, project search,
duplication, archive, or batch deletion.

#### Scenario: Rename from the primary UI
- **GIVEN** the current project is open
- **WHEN** the user invokes rename and confirms a valid title
- **THEN** the player SHALL show the new title
- **AND** no project-browser navigation SHALL be required

#### Scenario: Multiple projects exist in storage
- **GIVEN** repository storage contains more than one project
- **WHEN** the MVP application opens
- **THEN** the UI SHALL present only the most recently opened current project
- **AND** it SHALL NOT display search, copy, archive, or batch-delete project controls

### Requirement: Isolate high-frequency track rebuilds
A track card SHALL subscribe only to its own sampled high-frequency playback
state, and a position update for one track SHALL NOT rebuild unrelated track
cards or the complete player page.

#### Scenario: One track position advances
- **GIVEN** four track cards are visible
- **WHEN** only track 2 emits a sampled position change
- **THEN** track 2's progress region SHALL update
- **AND** unrelated track cards SHALL not rebuild because of that position event
- **AND** aggregate UI SHALL update only if an aggregate field changed

### Requirement: Sample progress for presentation
The presentation layer SHALL update visible progress on a configurable cadence
between 200 and 500 milliseconds during playback and SHALL keep active slider
drag state local to the slider.

#### Scenario: Drag while backend positions arrive
- **GIVEN** position snapshots continue while the user drags a seek slider
- **WHEN** the drag is active
- **THEN** the slider SHALL display its local drag value
- **AND** backend sampling SHALL NOT cause the thumb to jump
- **AND** release SHALL commit a validated seek

### Requirement: Reorder tracks accessibly
Mobile and desktop layouts SHALL provide a discoverable reorder interaction and
SHALL preserve keyboard/focus accessibility where the platform supports it.

#### Scenario: Reorder on desktop with keyboard
- **GIVEN** keyboard focus is on a track reorder control
- **WHEN** the user invokes the supported move action
- **THEN** the track SHALL move to the requested valid position
- **AND** focus SHALL remain in a predictable location

### Requirement: Present failures without collapsing the session
The UI SHALL show per-track errors on the affected card and session/storage
errors in an appropriate aggregate surface while leaving healthy controls
usable.

#### Scenario: One player fails during a four-track mix
- **GIVEN** three tracks remain healthy and one reports `AudioPlaybackFailed`
- **WHEN** presentation receives the states
- **THEN** only the failed card SHALL show the track failure treatment
- **AND** the other three track controls and aggregate controls SHALL remain usable

### Requirement: Explain system-interruption pauses
When the session is paused by a system interruption, the primary UI SHOULD
explain the pause cause and SHALL allow the user to keep an interrupted track
out of the later user-initiated resume set.

#### Scenario: Interruption pauses active tracks
- **GIVEN** a system interruption captured and paused tracks 1 and 2
- **WHEN** the player UI renders the paused session
- **THEN** it SHOULD display that playback was paused by a system interruption
- **AND** it SHALL expose a way to keep an eligible individual track paused

#### Scenario: User keeps one interrupted track paused
- **GIVEN** tracks 1 and 2 are eligible for interruption recovery
- **WHEN** the user marks track 2 to remain paused
- **THEN** the UI SHALL send an explicit opt-out command for track 2
- **AND** a later aggregate play SHALL not resume track 2

### Requirement: Show Web media capability before use
The Web UI SHALL use the platform capability model to label local-media
features experimental or unavailable before file selection and SHALL NOT
promise durable managed copies or browser-restart permission recovery.

#### Scenario: Session-only Web playback is available
- **GIVEN** the browser capability model permits only current-session file playback
- **WHEN** the user views the Web import control
- **THEN** the UI SHALL label the feature experimental and session-only
- **AND** it SHALL explain that restart recovery is unavailable

#### Scenario: Web local playback is unavailable
- **GIVEN** the browser capability model reports no local playback support
- **WHEN** the user views the Web player
- **THEN** the UI SHALL mark the file action unavailable
- **AND** core project UI that does not require a real audio device SHALL remain usable

### Requirement: Keep the Web core baseline buildable
The Web target SHALL compile the core domain code and basic responsive UI, and
tests that use fake players and do not require a real audio device SHALL run on
an appropriate Web-compatible test target.

#### Scenario: Build the basic Web application
- **GIVEN** durable managed media and real browser audio are capability-gated
- **WHEN** the Web application is compiled
- **THEN** the core domain and basic project/player UI SHALL compile
- **AND** native managed-media architecture SHALL remain unchanged

#### Scenario: Run fake-player Web-compatible tests
- **GIVEN** controller and presentation tests inject fake players and platform capabilities
- **WHEN** those tests run on their supported Web-compatible target
- **THEN** they SHALL verify core state and basic UI without a physical audio device
- **AND** passing them SHALL NOT be reported as native audio-backend evidence

### Requirement: Confirm unused-media cleanup
The MVP UI SHALL provide an explicit cleanup action for unused managed media,
SHALL show the candidate impact, and SHALL require confirmation before
deletion. It SHALL NOT present scheduled cleanup or a recoverable-trash promise.

#### Scenario: User reviews unused media
- **GIVEN** one or more media assets currently have zero project-track references
- **WHEN** the user opens the cleanup action
- **THEN** the UI SHALL show the candidate count and available size information
- **AND** no managed file SHALL be deleted before confirmation

#### Scenario: User cancels cleanup
- **GIVEN** cleanup candidates are displayed
- **WHEN** the user cancels the confirmation
- **THEN** the UI SHALL close or retain the review without invoking deletion
- **AND** every media-asset record and managed file SHALL remain

### Requirement: Avoid aggregate time semantics
The UI SHALL display independent track positions and durations and SHALL NOT
display a global progress bar or global duration that implies a shared
timeline.

#### Scenario: Tracks have unequal lengths
- **GIVEN** tracks have unequal durations and current positions
- **WHEN** the aggregate bar and cards are rendered
- **THEN** time values SHALL appear only in their per-track context
- **AND** the aggregate bar SHALL show controls and counts without global progress

### Requirement: Meet basic semantic accessibility
Interactive icons and sliders SHALL have labels, state semantics, keyboard or
assistive activation where supported, and touch targets suitable for the
platform.

#### Scenario: Screen reader inspects aggregate pause
- **GIVEN** tracks are currently playing
- **WHEN** assistive technology focuses the aggregate control
- **THEN** it SHALL announce an aggregate pause action and current relevant state
- **AND** it SHALL NOT be labeled as a single-track pause
