## ADDED Requirements

### Requirement: Use the Dark Compact Audio Console visual system
The player page SHALL use a dark-only visual system with a black/charcoal page
background, dark elevated surfaces, subtle low-contrast borders, warm gold as
the primary accent, and white/gray text hierarchy. Presentation Widgets SHALL
consume centralized color, spacing, radius, typography, and player-control
tokens rather than repeating literal visual values.

#### Scenario: Render the player on any supported platform
- **GIVEN** the application is running on iOS, macOS, Windows, Linux, Android, or Web
- **WHEN** the user opens the primary player page
- **THEN** the page SHALL use the new dark visual system
- **AND** warm gold SHALL be its primary visual accent
- **AND** the old light player and blue/indigo primary treatment SHALL NOT remain

#### Scenario: Inspect component styling
- **GIVEN** the header, status bar, track cards, sliders, and master dock are rendered
- **WHEN** their presentation values are resolved
- **THEN** shared theme or design tokens SHALL provide their recurring colors, spacing, radii, and typography
- **AND** individual Widgets SHALL NOT require duplicated hard-coded visual systems

### Requirement: Present the approved header and import status area
The page SHALL render a custom `PlayerHeader` that visually blends with the
background and contains a menu control, fixed primary title `叠声`, the real
current `project.title` as its subdued single-line subtitle, and a settings
action only when `onSettingsPressed` is provided. A separate
`ProjectStatusBar` SHALL contain only an audio/playback-state icon, actual
total-track count, actual `MixSessionState.playingCount`, and a right-aligned
`导入音频` action; it SHALL NOT repeat `project.title`.

#### Scenario: Render the current project title
- **GIVEN** the current project title is `深夜耳语`
- **WHEN** the player page finishes rendering
- **THEN** the Header SHALL display fixed primary title `叠声`
- **AND** the Header subtitle SHALL display `深夜耳语`
- **AND** `ProjectStatusBar` SHALL NOT repeat `深夜耳语`

#### Scenario: Use a default or fixture project name
- **GIVEN** the current project title is `多音轨播放器`
- **WHEN** the player page finishes rendering
- **THEN** the Header subtitle SHALL display `多音轨播放器` as the current project title
- **AND** the UI SHALL NOT treat `多音轨播放器` as a second fixed product subtitle

#### Scenario: Lay out a long project title
- **GIVEN** the current project title exceeds the Header's available width
- **WHEN** the page finishes layout
- **THEN** the project title SHALL remain on one line
- **AND** it SHALL use ellipsis
- **AND** it SHALL NOT cover or displace the trailing action region
- **AND** it SHALL NOT change the Header's fixed vertical structure
- **AND** its complete value SHALL remain available through Tooltip, Semantics, or a project-action entry
- **AND** it SHALL NOT auto-scroll or share state with track filename animation

#### Scenario: Expand the project title on a wide screen
- **GIVEN** the Header receives more horizontal space than a phone
- **WHEN** it lays out the title and trailing actions
- **THEN** the project-title region SHALL use the increased available width
- **AND** the Header SHALL retain its single-line subtitle and fixed vertical structure

#### Scenario: Show settings with a callback
- **GIVEN** `PlayerHeader` receives a valid `onSettingsPressed` callback
- **WHEN** the Header finishes rendering
- **THEN** the Header SHALL display an enabled settings button
- **AND** the settings button SHALL have an accessible label
- **AND** activating the button SHALL invoke that callback

#### Scenario: Hide settings without a callback
- **GIVEN** `PlayerHeader` does not receive `onSettingsPressed`
- **WHEN** the Header finishes rendering
- **THEN** the Header SHALL NOT display a settings button
- **AND** no settings control SHALL exist in the Semantics tree
- **AND** the title region SHALL retain stable layout
- **AND** the UI SHALL NOT expose a disabled or enabled-no-op settings action

#### Scenario: Display the top import action
- **GIVEN** the user opens the multi-track player page
- **WHEN** the page finishes rendering
- **THEN** the top area SHALL display a `导入音频` button
- **AND** the top area SHALL NOT display a `全部暂停` button
- **AND** the import button SHALL delegate to the existing import flow and platform capability boundary

#### Scenario: Display live track counts
- **GIVEN** a project contains four tracks and three count as playing in the current session state
- **WHEN** the project status area renders
- **THEN** it SHALL display a total count of four tracks
- **AND** it SHALL display a playing count of three
- **AND** the playing count SHALL receive warm-gold emphasis
- **AND** neither value SHALL be hard-coded
- **AND** it SHALL NOT display the current project title

#### Scenario: Render on a wide window
- **GIVEN** the header and status area have substantially more width than a phone
- **WHEN** they are laid out
- **THEN** they SHALL stretch to the available width
- **AND** the status text and import action SHALL separate using flexible space
- **AND** they SHALL NOT reorganize into a desktop toolbar or use a phone-width maximum

### Requirement: Identify tracks without artwork
Each track card SHALL use an ordered numeric badge as its visual identity and
SHALL NOT render artwork, generated artwork, or an artwork placeholder. The
badge SHALL be a rounded square, SHALL NOT act as the play control, and SHALL
communicate normal, playing, failed, and disabled states without relying on
color alone for failure.

#### Scenario: Render a local audio track
- **GIVEN** the project contains a local audio file
- **WHEN** the system displays its track card
- **THEN** the card SHALL NOT display artwork
- **AND** it SHALL NOT display a blank artwork placeholder
- **AND** it SHALL NOT generate pseudo-artwork
- **AND** it SHALL display the track's ordered numeric badge

#### Scenario: Render badge states
- **GIVEN** four ordered tracks include playing, normal, failed, and disabled states
- **WHEN** their badges render
- **THEN** badge identities SHALL follow the warm-gold, magenta, cyan-blue, and teal cycle
- **AND** playing SHALL increase visual emphasis
- **AND** failure SHALL include danger treatment plus non-color error semantics
- **AND** disabled state SHALL reduce emphasis

### Requirement: Display exact original filenames
A track card SHALL display `MediaAsset.originalName` verbatim as a single-line
filename, including case, numeric prefixes, underscores, brackets,
parentheses, and extension. The UI SHALL NOT create a cleaned `displayName`,
substitute a prettified title, or repeat the format as a separate normal label.

#### Scenario: Display punctuation and extension
- **GIVEN** an imported asset's original filename is `voice_track_(final)_v2_48kHz_24bit.wav`
- **WHEN** its track card displays the filename
- **THEN** the UI SHALL display `voice_track_(final)_v2_48kHz_24bit.wav` unchanged
- **AND** it SHALL NOT remove underscores, parentheses, suffixes, or the extension
- **AND** it SHALL NOT create a cleaned `displayName`

#### Scenario: Avoid duplicated format metadata
- **GIVEN** the visible original filename already ends in `.wav`, `.mp3`, `.m4a`, or `.flac`
- **WHEN** the normal track header renders
- **THEN** the card SHALL NOT repeat `WAV`, `MP3`, `M4A`, or `FLAC` as a separate format label

#### Scenario: Stretch the filename region
- **GIVEN** a card becomes wider on tablet, desktop, or Web
- **WHEN** its header is laid out
- **THEN** the filename region SHALL consume the additional flexible space
- **AND** the more-actions control SHALL retain a bounded trailing region

### Requirement: Provide controlled full-filename inspection
`OverflowFilenameText` SHALL remain static when the filename fits. When it
overflows, the UI SHALL permit inspection of the full original filename while
limiting automatic horizontal motion to at most one active track, delaying
motion before it begins, pausing at the end, suspending motion during track-list
scrolling, and honoring Reduce Motion. Its viewport SHALL clip while the moved
text itself remains laid out at its complete intrinsic width; an ellipsized
viewport-width text node SHALL NOT be translated as a substitute for revealing
the original trailing characters.

#### Scenario: Render a short filename
- **GIVEN** `track_01_low_pulse.wav` fits in the available filename width
- **WHEN** `OverflowFilenameText` renders
- **THEN** the filename SHALL remain static
- **AND** no horizontal animation SHALL be scheduled

#### Scenario: Activate one long filename
- **GIVEN** `【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac` exceeds the available width
- **AND** its track is the single selected or user-activated filename track
- **WHEN** the activation delay of approximately `800–1200` milliseconds elapses
- **THEN** the filename SHALL move horizontally at approximately `28–36` logical pixels per second
- **AND** it SHALL pause after reaching the end
- **AND** the user SHALL be able to inspect the complete filename

#### Scenario: Reveal the trailing original filename
- **GIVEN** an active filename exceeds its viewport
- **WHEN** its motion reaches the end offset
- **THEN** the rightmost original characters, including any extension, SHALL be visible
- **AND** the revealed text SHALL come from the complete original intrinsic layout

#### Scenario: Prevent simultaneous marquees
- **GIVEN** several visible tracks have overflowing filenames and several tracks are playing
- **WHEN** one track is selected or explicitly activated for filename motion
- **THEN** only that filename SHALL be eligible for automatic movement
- **AND** all other filenames SHALL NOT continuously scroll

#### Scenario: Scroll the track list
- **GIVEN** an active filename is moving
- **WHEN** the user scrolls `TrackList`
- **THEN** automatic filename motion SHALL pause or be suppressed during list scrolling
- **AND** resumption SHALL wait until scrolling settles

#### Scenario: Honor Reduce Motion
- **GIVEN** the platform Reduce Motion preference is enabled
- **WHEN** an overflowing filename becomes active
- **THEN** automatic filename movement SHALL remain disabled
- **AND** tap, long-press, tooltip, dialog, or bottom-sheet interaction SHALL still expose the complete filename

#### Scenario: Dispose an animated filename
- **GIVEN** an overflowing filename owns active animation resources
- **WHEN** its track is removed or the Widget is disposed
- **THEN** every animation controller, scroll controller, timer, and listener it owns SHALL be released
- **AND** no ticker or post-disposal callback failure SHALL occur

### Requirement: Use compact custom track-card presentation
Track cards SHALL use a compact dark surface with a subtle border, restrained
elevation, approximately `14–18` logical-pixel radius, approximately `8–12`
logical-pixel inter-card spacing, and approximately `14–18` logical-pixel page
horizontal padding. At default text scale on iPhone 13 mini, the visual target
height SHALL be approximately `140–155` logical pixels without using a hard
height that breaks accessibility.

#### Scenario: Render four default-scale cards on iPhone 13 mini
- **GIVEN** a four-track project and default text scale on iPhone 13 mini
- **WHEN** track cards render
- **THEN** their layout SHALL use the compact target proportions
- **AND** they SHALL NOT resemble default high-elevation Material cards
- **AND** the list SHALL remain independently scrollable

#### Scenario: Increase text scale
- **GIVEN** the user increases the platform text scale
- **WHEN** a track card can no longer fit the default visual target height
- **THEN** the card SHALL grow or reflow within the same component structure
- **AND** controls and text SHALL NOT overlap or crash

### Requirement: Provide independent compact track transport
Every seekable track card SHALL provide centered back-10-seconds,
play/pause/replay, and forward-10-seconds controls. The warm-gold filled
play/pause control SHALL be the card's primary focus; skip controls SHALL be
secondary, SHALL retain approximately `44` logical-pixel interactive targets,
and SHALL affect only that track through existing controller commands.

#### Scenario: Seek backward ten seconds
- **GIVEN** a seekable track is positioned later than ten seconds
- **WHEN** the user activates its back-10-seconds control
- **THEN** the UI SHALL delegate a clamped seek target to that track's existing seek command
- **AND** sibling track positions SHALL remain unchanged

#### Scenario: Disable skip for unavailable duration
- **GIVEN** a track does not expose a seekable duration
- **WHEN** its transport controls render
- **THEN** its back-10-seconds and forward-10-seconds actions SHALL be disabled
- **AND** the UI SHALL NOT invent a duration or seek range

#### Scenario: Render loading and failure transport
- **GIVEN** a track is loading, buffering, or failed
- **WHEN** its primary transport renders
- **THEN** loading or buffering SHALL have an accessible progress treatment
- **AND** failure SHALL provide an explicit retry or error-details entry
- **AND** healthy sibling controls SHALL remain usable

### Requirement: Limit persistent track status text
Normal ready and paused track cards SHALL not display a `就绪` label.
Persistent track-status text SHALL be limited to loading, buffering,
missing-file, unsupported-format, and playback-failure treatment.

#### Scenario: Render ready or paused state
- **GIVEN** a track is in ready or paused state
- **WHEN** its card is rendered
- **THEN** the card SHALL NOT display `就绪`
- **AND** its transport icon and other controls SHALL communicate the usable state

#### Scenario: Render an actionable failure
- **GIVEN** a track's file is missing, its format is unsupported, or playback failed
- **WHEN** its card is rendered
- **THEN** the card SHALL display the applicable actionable status text
- **AND** the failure SHALL NOT be represented by color alone

### Requirement: Apply one component structure to all supported platforms
iOS, macOS, Windows, Linux, Android, and Web SHALL use the same dark header,
project status/import row, no-cover track card, numeric badge, per-track
controls, custom slider language, and fixed master dock. Platform capability
messages and native interaction conventions MAY differ without retaining the
old player shell.

#### Scenario: Enter the player on every supported platform
- **GIVEN** the application is running on any supported platform
- **WHEN** the user enters the primary player page
- **THEN** the page SHALL use the new shared dark components
- **AND** it SHALL NOT retain the old light player interface on desktop, Web, or any secondary platform

#### Scenario: Preserve the Web capability boundary
- **GIVEN** Web supports only experimental current-session file playback
- **WHEN** the shared player UI renders
- **THEN** it SHALL use the same visual component structure
- **AND** it SHALL continue to disclose the existing experimental/session-only capability
- **AND** the visual redesign SHALL NOT promise durable Web import or restart recovery

## MODIFIED Requirements

### Requirement: Preserve the mobile information hierarchy
The player SHALL present a custom header, project context, aggregate playing
count, top import action, an ordered vertical track-card collection, and a
fixed bottom aggregate control dock on mobile and every other supported
platform.

#### Scenario: Display an active mobile project
- **GIVEN** a project contains four tracks in mixed playback states
- **WHEN** the mobile player is shown
- **THEN** the user SHALL be able to see project context, playing count, each ordered track, and aggregate controls without navigating to settings
- **AND** `TrackList` SHALL scroll independently from the fixed `MasterControlDock`

#### Scenario: Display a one-track project
- **GIVEN** the current project contains one track
- **WHEN** the mobile player is shown
- **THEN** the single track card and all aggregate controls SHALL remain usable
- **AND** the UI SHALL NOT require multiple tracks

#### Scenario: Keep the last card clear of the dock
- **GIVEN** the track collection extends beyond the visible viewport
- **WHEN** the user scrolls to the final card
- **THEN** the list SHALL provide enough bottom space for the final card to remain visible and operable
- **AND** the fixed dock SHALL NOT obscure its controls

### Requirement: Expose complete track-card state
Each track card SHALL present ordered numeric identity, exact original
filename, independent position and duration, independent back/play-pause/forward
transport, track volume/mute, loading or error state, and access to applicable
reload, remove, keep-paused, and reorder actions. It SHALL NOT display artwork
or a duplicate format label.

#### Scenario: Reorder from a non-interactive card surface
- **GIVEN** track reordering is available
- **WHEN** a user holds a card's non-interactive surface for approximately three seconds
- **THEN** the UI SHALL enter reorder drag with explicit visual feedback and available lightweight haptic feedback
- **AND** buttons, sliders, popup menus, and filename inspection SHALL NOT initiate the drag
- **AND** release, cancellation, removal, and disposal SHALL clear pending gesture state
- **AND** keyboard and assistive users SHALL retain equivalent move-up and move-down reorder actions

#### Scenario: Render a failed track card
- **GIVEN** a track failed because its managed file is missing
- **WHEN** its card is rendered
- **THEN** the card SHALL show a user-understandable missing-file message
- **AND** diagnostics SHALL remain available
- **AND** reload/re-import and remove actions SHALL be reachable
- **AND** the failure SHALL NOT replace or hide sibling controls

#### Scenario: Render unknown duration
- **GIVEN** a track position exists but duration is unknown
- **WHEN** its card is rendered
- **THEN** the card SHALL avoid a misleading determinate progress fraction
- **AND** it SHALL NOT invent a total time
- **AND** its seek and skip controls SHALL be disabled

#### Scenario: Render a completed track
- **GIVEN** a track is completed at its duration
- **WHEN** its card is rendered
- **THEN** the card SHALL show the position at the end
- **AND** its play action SHALL communicate replay from the beginning
- **AND** replay SHALL delegate to the existing completed-track behavior

### Requirement: Keep master volume directly accessible
Master volume SHALL be directly reachable in the fixed
`MasterControlDock` on mobile, tablet, desktop, and Web and SHALL NOT require
opening settings.

#### Scenario: Adjust master volume on the player page
- **GIVEN** the player page is open on any supported platform
- **WHEN** the user adjusts the dock's labeled master-volume slider
- **THEN** the dock SHALL display the latest actual master-volume percentage
- **AND** the final change SHALL be sent to the existing session controller
- **AND** the slider SHALL NOT directly access any player instance

#### Scenario: Propagate master volume through existing behavior
- **GIVEN** master volume changes while tracks have independent volumes and mute states
- **WHEN** the session applies the new master volume
- **THEN** each track's effective volume SHALL continue to be calculated by existing Application/domain behavior
- **AND** the Presentation layer SHALL NOT reimplement the effective-volume formula

### Requirement: Use multi-track aggregate controls
The fixed bottom `MasterControlDock` SHALL be the only primary aggregate
play/pause entry on the player page. It SHALL show actual playing and total
counts, aggregate state text, and master volume, SHALL delegate aggregate
commands to the existing session state machine, and SHALL NOT use
previous/next-track or co-equal persistent stop controls.

#### Scenario: Keep master controls on one horizontal row
- **GIVEN** the dock renders at default, narrow, or enlarged text scale
- **WHEN** aggregate controls are visible
- **THEN** aggregate play/pause, compact count/state, master-volume icon, flexible slider, and fixed percentage SHALL remain in one horizontal control row
- **AND** the master-volume control SHALL NOT move to a second row

#### Scenario: Session is in a mixed state
- **GIVEN** some tracks are playing and others are individually paused
- **WHEN** aggregate controls are rendered
- **THEN** the dock SHALL communicate the mixed state and actual playing/total count
- **AND** aggregate pause/play SHALL delegate to the explicit session state machine

#### Scenario: Pause and resume from the dock
- **GIVEN** the user operates the bottom aggregate play/pause button
- **WHEN** `MixSessionState` changes
- **THEN** the UI SHALL invoke existing `MixSessionController` behavior
- **AND** the Presentation layer SHALL NOT construct an alternative aggregate or interruption resume set

#### Scenario: Locate aggregate controls
- **GIVEN** the primary player page is rendered
- **WHEN** the user inspects its top and bottom controls
- **THEN** the top area SHALL NOT contain a duplicate aggregate pause action
- **AND** the bottom dock SHALL contain the sole primary aggregate play/pause action
- **AND** stop MAY remain reachable only as a secondary action

### Requirement: Isolate high-frequency track rebuilds
A track card SHALL subscribe only to its own sampled playback state.
High-frequency progress, filename animation, track-volume, and aggregate state
updates SHALL be partitioned so unrelated cards, static card regions, the
header, and the complete page do not rebuild without a selected value change.

#### Scenario: One track position advances
- **GIVEN** four track cards are visible
- **WHEN** only track 2 emits a sampled position change
- **THEN** track 2's progress region SHALL update
- **AND** unrelated track cards SHALL NOT rebuild because of that position event
- **AND** track 2's static badge and filename SHALL NOT rebuild solely for the position event
- **AND** aggregate UI SHALL update only if an aggregate field changed

#### Scenario: Master volume changes
- **GIVEN** several track cards and the master dock are visible
- **WHEN** the user changes master volume
- **THEN** the dock SHALL update its master-volume presentation
- **AND** track cards SHALL NOT rebuild solely because backend effective volume changed

#### Scenario: Remove an animated track
- **GIVEN** a track card owns filename animation and state subscriptions
- **WHEN** the track is removed
- **THEN** its presentation resources SHALL be disposed
- **AND** the underlying player lifecycle SHALL remain owned by the existing session/controller boundary

### Requirement: Sample progress for presentation
The Presentation layer SHALL update each visible track's progress on a
configurable cadence between `200` and `500` milliseconds, keep active seek
preview state local to that track, and commit the existing seek command only
when the drag ends.

#### Scenario: Drag while backend positions arrive
- **GIVEN** position snapshots continue while the user drags a seek slider
- **WHEN** the drag is active
- **THEN** the slider SHALL display its local drag value
- **AND** backend sampling SHALL NOT cause the thumb to jump
- **AND** release SHALL commit one validated seek for that track

#### Scenario: Stretch a progress slider
- **GIVEN** the track card receives additional horizontal width
- **WHEN** its progress row is laid out
- **THEN** the slider SHALL consume the flexible remaining width
- **AND** current-time and total-time labels SHALL retain predictable tabular-figure slots
- **AND** the labels SHALL NOT overlap or become arbitrarily separated from the slider

### Requirement: Meet basic semantic accessibility
Interactive icons and sliders SHALL have labels, state/value semantics,
keyboard or assistive activation where supported, and suitable touch targets.
Filename motion SHALL honor Reduce Motion, error states SHALL not rely on color,
and increased text scale SHALL not crash or overlap essential controls.

#### Scenario: Screen reader inspects aggregate pause
- **GIVEN** tracks are currently playing
- **WHEN** assistive technology focuses the aggregate control
- **THEN** it SHALL announce an aggregate pause action and current relevant state
- **AND** it SHALL NOT be labeled as a single-track pause

#### Scenario: Screen reader inspects track controls
- **GIVEN** a track card is focused by assistive technology
- **WHEN** focus moves across its controls
- **THEN** play/pause, back 10 seconds, forward 10 seconds, mute, volume, and more actions SHALL expose distinct labels and current values
- **AND** error meaning SHALL be available through text or semantics in addition to color

#### Scenario: Use enlarged text
- **GIVEN** the platform text scale is increased
- **WHEN** the header, status row, track cards, and master dock render
- **THEN** the page SHALL remain operable without an exception
- **AND** essential labels and controls SHALL not overlap

### Requirement: Use a shared stretched wide-screen layout
At iPad, tablet, desktop, and wide-Web widths, the application SHALL use the
same vertical player hierarchy used on mobile and SHALL stretch the header,
project status/import row, track cards, sliders, filename region, and fixed
master dock across the available width. It SHALL NOT introduce a sidebar,
split view, multi-column cards, desktop-only toolbar/control panel, maximum
content width, or centered phone-width column in this change.

#### Scenario: Cross the former desktop breakpoint
- **GIVEN** the player is showing an open project
- **WHEN** the viewport grows beyond the former desktop breakpoint
- **THEN** the same vertical component hierarchy SHALL remain
- **AND** regions SHALL expand horizontally
- **AND** playback/session state SHALL remain unchanged
- **AND** no sidebar or multi-column card layout SHALL appear

#### Scenario: Use an ultrawide window
- **GIVEN** the application runs in an iPad landscape, macOS, Windows, Linux, or wide-Web viewport
- **WHEN** available width greatly exceeds a phone width
- **THEN** the content SHALL use the available width without a phone-sized maximum
- **AND** sliders and filename space SHALL expand flexibly
- **AND** time labels, transport controls, and dock controls SHALL remain usable and non-overlapping

#### Scenario: Render a 320-logical-pixel viewport
- **GIVEN** the player has only `320` logical pixels of width
- **WHEN** the shared components render
- **THEN** flexible controls and spacing SHALL adapt within the same component hierarchy
- **AND** essential controls SHALL not overflow or overlap
- **AND** the implementation SHALL NOT use screenshot-specific absolute positioning

## RENAMED Requirements

- FROM: `### Requirement: Maintain width-independent player usability`
- TO: `### Requirement: Use a shared stretched wide-screen layout`
