## ADDED Requirements

### Requirement: Create and select a default project
The persistence/application layer SHALL support creation of projects with a
stable identity, editable title, master volume, timestamps, and an initially
empty ordered project-track collection. On first launch, the MVP SHALL
automatically create and open one default project.

#### Scenario: First launch creates an empty default project
- **GIVEN** project storage is available and contains no project
- **WHEN** the application starts for the first time
- **THEN** the system SHALL persist a default project with a unique identity and localized default title
- **AND** the system SHALL open it with an empty track collection

#### Scenario: Storage fails during creation
- **GIVEN** project storage cannot commit a new project
- **WHEN** first-launch bootstrap attempts to create the default project
- **THEN** the system SHALL report a `DatabaseFailure` or `StorageUnavailable`
- **AND** the system SHALL NOT present an unpersisted project as saved

### Requirement: Manage project tracks
The system SHALL allow a user to add imported local-media assets as tracks,
remove tracks, and reload a track without coupling the stored track record to a
runtime player instance. `ProjectTrack` SHALL represent the project association
and SHALL reference a separate `MediaAsset`.

#### Scenario: Add an imported asset
- **GIVEN** an open project and a successfully managed local-media asset
- **WHEN** the user adds the asset to the project
- **THEN** the system SHALL persist a new `ProjectTrack` referencing the asset with default volume `1.0`, mute disabled, saved position zero, and the next order value
- **AND** the system SHALL create runtime playback state separately

#### Scenario: Reuse one media asset in multiple projects
- **GIVEN** a managed `MediaAsset` already exists
- **AND** projects A and B are stored
- **WHEN** application code adds that asset to both projects
- **THEN** two distinct `ProjectTrack` records SHALL reference the same asset identity
- **AND** each project track SHALL retain independent order, volume, mute, position, and completion state

#### Scenario: Remove a track
- **GIVEN** a project containing a `ProjectTrack` that references a managed `MediaAsset`
- **WHEN** the user confirms track removal
- **THEN** the system SHALL remove only the `ProjectTrack` association transactionally
- **AND** the system SHALL close and dispose that track's runtime resources
- **AND** the system SHALL retain the `MediaAsset` record and managed copy
- **AND** the system SHALL leave all sibling tracks in the project

### Requirement: Maintain deterministic track order
The system SHALL persist a total deterministic order for tracks and SHALL update
reordering changes atomically.

#### Scenario: Reorder tracks
- **GIVEN** a project whose track order is 1, 2, 3, 4
- **WHEN** the user moves track 4 between tracks 1 and 2
- **THEN** the system SHALL persist the order 1, 4, 2, 3 in one transaction
- **AND** restoring the project SHALL produce the same order

#### Scenario: Reorder persistence fails
- **GIVEN** a visible order and a previously persisted order
- **WHEN** a reorder transaction fails
- **THEN** the system SHALL report a structured database failure
- **AND** the system SHALL reconcile the visible order to the last committed order

### Requirement: Save and reopen projects
The system SHALL persist project and track edits and SHALL allow a previously
saved project to be reopened after the application restarts. The MVP SHALL
automatically open the most recently opened project.

#### Scenario: Reopen a saved project
- **GIVEN** a project with multiple ordered tracks and persisted controls
- **WHEN** the application restarts
- **THEN** the system SHALL restore the project identity, title, track metadata, order, master volume, track volumes, mute states, and saved positions
- **AND** the system SHALL select that project because it has the latest committed `lastOpenedAt`
- **AND** the system SHALL create fresh runtime players rather than deserialize prior player instances

### Requirement: Rename the current project
The MVP SHALL allow the user to edit and persist the current project name.

#### Scenario: Rename the current project
- **GIVEN** the current project has its default title
- **WHEN** the user enters a valid new title and confirms
- **THEN** the system SHALL persist the new title for that project
- **AND** a later application restart SHALL display the new title

### Requirement: Isolate project data from runtime and UI state
Persistent project models SHALL NOT contain concrete audio-player instances,
stream subscriptions, loading phases, live positions, slider drag values,
selection, card expansion, or desktop navigation state.

#### Scenario: Serialize a project during playback
- **GIVEN** one track is buffering, another is playing, and a slider is being dragged
- **WHEN** the project is mapped to persistent storage
- **THEN** the system SHALL store only approved durable fields and a checkpointed position
- **AND** the system SHALL NOT serialize plugin, stream, or ephemeral presentation objects

### Requirement: Validate project invariants
The system SHALL enforce unique identities, valid foreign keys, finite volume
values in `[0.0, 1.0]`, non-negative durations and positions, and unique order
slots within a project.

#### Scenario: Reject invalid volume
- **GIVEN** a track update contains a non-finite or out-of-range volume
- **WHEN** the application validates the update
- **THEN** the system SHALL reject or clamp it at the application boundary according to the approved controller contract
- **AND** the system SHALL NOT persist an invalid numeric value

#### Scenario: Reject an orphan track
- **GIVEN** no project exists for a proposed project identity
- **WHEN** a track insert is attempted for that identity
- **THEN** the database SHALL reject the orphan track
- **AND** the application SHALL expose a structured database failure

### Requirement: Support multiple projects without cross-contamination
The domain, database, and repository API SHALL support more than one project
without a permanent singleton assumption, and commands for one open project
SHALL NOT mutate project tracks belonging to another project. The MVP UI SHALL
present only the current project and SHALL NOT expose a full project browser.

#### Scenario: Repository opens another stored project
- **GIVEN** projects A and B contain different tracks
- **WHEN** application code closes A and opens B through the repository/session API
- **THEN** the system SHALL checkpoint and dispose project A runtime resources
- **AND** the system SHALL load only project B tracks into the active session

#### Scenario: MVP user looks for project management
- **GIVEN** multiple projects exist in storage
- **WHEN** the user opens the MVP player navigation
- **THEN** the UI SHALL present only the current project and its rename action
- **AND** the UI SHALL NOT expose project search, duplication, archive, batch deletion, or a full browser

### Requirement: Support one through eight project tracks
The MVP SHALL support projects containing one through eight project tracks,
SHALL allow playback when only one track exists, and SHALL NOT encode eight as
an architectural maximum.

#### Scenario: Play a one-track project
- **GIVEN** the current project contains one ready project track
- **WHEN** the user plays that track or executes aggregate play
- **THEN** the system SHALL play the single track normally
- **AND** the UI SHALL NOT require a second track

#### Scenario: Store eight project tracks
- **GIVEN** the current project contains eight valid managed-media references
- **WHEN** the project is saved and restored
- **THEN** all eight project tracks SHALL retain their independent controls and order
- **AND** the model SHALL NOT reject a future ninth track solely because eight was the MVP design range
