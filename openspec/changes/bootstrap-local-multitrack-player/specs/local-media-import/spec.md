## ADDED Requirements

### Requirement: Abstract local file selection
The system SHALL access platform file-selection UI through a `LocalFilePicker`
application boundary and SHALL NOT expose picker-plugin types to domain or
session code.

#### Scenario: Select multiple audio files
- **GIVEN** the platform supports multi-file selection
- **WHEN** the user selects multiple files
- **THEN** the picker boundary SHALL return application-owned candidate descriptors
- **AND** cancellation SHALL return a non-error cancelled result

#### Scenario: Selection permission is denied
- **GIVEN** the platform denies access to a selected file
- **WHEN** the import service attempts to open it
- **THEN** the system SHALL report `PermissionDenied`
- **AND** the system SHALL continue to offer import for other files

### Requirement: Copy native imports into managed storage
On native supported platforms, the system SHALL stream-copy a selected file
into an application-managed media directory before considering the import
durable.

#### Scenario: Import from a temporary picker location
- **GIVEN** a selected audio file is accessible only during the picker grant
- **WHEN** import succeeds
- **THEN** the system SHALL play and restore from the managed copy
- **AND** the database SHALL retain the managed location plus original file metadata
- **AND** future playback SHALL NOT require the original temporary permission

#### Scenario: Import a long file
- **GIVEN** a selected audio file is larger than available Dart heap capacity
- **WHEN** it is imported
- **THEN** the system SHALL copy it in bounded streaming chunks
- **AND** the system SHALL NOT load the complete file into Dart memory

### Requirement: Commit imports consistently
The system SHALL use a temporary managed filename, same-directory finalization,
and transactional `MediaAsset` plus initial `ProjectTrack` insertion so a
failed import does not appear as a complete track.

#### Scenario: Copy fails before finalization
- **GIVEN** storage becomes unavailable while copying
- **WHEN** the copy fails
- **THEN** the system SHALL report `FileImportFailed` or `StorageUnavailable`
- **AND** the system SHALL NOT insert a playable media-asset/project-track pair
- **AND** the system SHALL remove or schedule cleanup of the partial file

#### Scenario: Database insertion fails after copy
- **GIVEN** a managed file copy has completed
- **WHEN** the asset-and-track database transaction fails
- **THEN** the system SHALL report `DatabaseFailure`
- **AND** the system SHALL remove or record the unreferenced managed file for deterministic cleanup

### Requirement: Attempt the MVP audio formats
The import preflight SHALL recognize MP3, M4A/AAC, WAV, and FLAC candidates, and
actual backend decoding SHALL determine whether a particular file and encoding
is playable on the current platform.

#### Scenario: Supported file loads
- **GIVEN** a selected MP3, M4A/AAC, WAV, or FLAC file is decodable by the active backend
- **WHEN** managed import and player loading complete
- **THEN** the system SHALL mark the track ready
- **AND** the system SHALL preserve a valid extension on the managed copy

#### Scenario: Extension is recognized but encoding is not
- **GIVEN** a candidate extension is recognized but its content is not decodable
- **WHEN** the player attempts to load it
- **THEN** the system SHALL report `UnsupportedAudioFormat` or `AudioLoadFailed` with diagnostic details
- **AND** the system SHALL NOT crash or stop sibling tracks

### Requirement: Preserve useful file metadata
The system SHALL persist the original filename, managed locator, extension,
byte size, import timestamp, and available original modification/MIME metadata,
and SHALL permit duration to remain unknown.

#### Scenario: Duration cannot be parsed
- **GIVEN** a copied file is accessible but the backend cannot determine duration
- **WHEN** the track is loaded
- **THEN** the system SHALL retain the imported track with unknown duration or a structured load failure as appropriate
- **AND** the system SHALL NOT invent a duration

### Requirement: Handle missing or externally damaged managed files
The system SHALL detect a missing, unreadable, moved, deleted, or corrupt managed
file and SHALL offer removal or re-import without terminating the project.

#### Scenario: Managed file is missing during restore
- **GIVEN** a persisted track points to a managed file that no longer exists
- **WHEN** the project is restored
- **THEN** that track SHALL enter a failed state with `AudioFileMissing`
- **AND** all other valid tracks SHALL continue loading
- **AND** the user SHALL be able to remove or re-import the failed track

### Requirement: Treat duplicates safely
The MVP SHALL allow duplicate imports as separate managed assets and SHALL NOT
block the UI isolate to compute a full-file hash.

#### Scenario: Import the same source twice
- **GIVEN** a file with matching inexpensive metadata has already been imported
- **WHEN** the user imports it again
- **THEN** the system SHALL create a distinct managed asset and track unless the user cancels after an optional warning
- **AND** the system SHALL NOT claim byte-for-byte equality without a verified fingerprint

### Requirement: Bound file-processing work
Copying, metadata inspection, and any future full-file fingerprinting SHALL avoid
unbounded UI-isolate work and SHALL expose progress or cancellation hooks for
long operations.

#### Scenario: Cancel an in-progress large import
- **GIVEN** a large file copy is in progress
- **WHEN** the user cancels import
- **THEN** the system SHALL stop the copy at a safe boundary
- **AND** the system SHALL clean up partial managed data
- **AND** no track SHALL be persisted for that cancelled item

### Requirement: Keep media assets after project-track removal
Removing a `ProjectTrack` SHALL NOT delete its referenced `MediaAsset` row or
managed copy, even when no other project track references that asset.

#### Scenario: Remove the last project-track reference
- **GIVEN** one `MediaAsset` has exactly one `ProjectTrack` reference
- **WHEN** the user removes that project track
- **THEN** the project-track association SHALL be deleted
- **AND** the media-asset record and managed file SHALL remain available as unused media

### Requirement: Clean unused media only with confirmation
The MVP SHALL provide a user-confirmed cleanup operation for unused managed
media, SHALL NOT run automatic scheduled cleanup, and SHALL NOT implement a
recoverable trash. Reference counts SHALL include project tracks from every
stored project, not only the currently presented project.

#### Scenario: Confirm cleanup of an unreferenced asset
- **GIVEN** an asset has zero project-track references and its managed file exists
- **AND** the UI has shown the user the proposed cleanup and received confirmation
- **WHEN** cleanup re-checks the reference count immediately before deletion
- **THEN** the system SHALL delete the managed file and media-asset record
- **AND** the system SHALL report the item as cleaned only after its cleanup workflow succeeds

#### Scenario: Asset becomes referenced before deletion
- **GIVEN** an asset appeared unused when the cleanup candidates were shown
- **AND** a project track references it before cleanup reaches file deletion
- **WHEN** cleanup re-checks its reference count
- **THEN** the system SHALL skip that asset
- **AND** the system SHALL NOT delete its managed file or media-asset record

#### Scenario: Asset is used only by a non-current project
- **GIVEN** an asset has no reference in the current project
- **AND** a different stored project contains a project-track reference to it
- **WHEN** unused-media candidates are queried
- **THEN** the asset SHALL NOT be listed as unused
- **AND** cleanup SHALL NOT delete its managed file or media-asset record

#### Scenario: Application remains idle with unused media
- **GIVEN** one or more unused media assets exist
- **WHEN** time passes without the user invoking and confirming cleanup
- **THEN** the system SHALL retain those assets and files
- **AND** no scheduled cleanup SHALL run

### Requirement: Declare platform media capabilities before use
The system SHALL use an explicit platform capability model to declare durable
managed import, session-only file playback, and restart-recovery support before
the user starts a file operation.

#### Scenario: Web provides session-only file playback
- **GIVEN** the current browser supports selecting and playing a file only for the current session
- **WHEN** the Web UI offers that operation
- **THEN** the capability model SHALL mark durable managed copy and restart recovery unavailable
- **AND** the UI SHALL label session-only playback experimental
- **AND** the system SHALL NOT promise access after browser restart

#### Scenario: Web file playback is unavailable
- **GIVEN** the browser cannot satisfy the session-only playback capability
- **WHEN** the user views the import surface
- **THEN** the UI SHALL mark local media playback unavailable before selection
- **AND** the system SHALL NOT wait for a runtime playback failure to infer the capability
