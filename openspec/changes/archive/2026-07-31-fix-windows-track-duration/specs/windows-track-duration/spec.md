## Purpose

Provide a reliable, observable duration contract for locally loaded audio tracks on Windows so timelines, validation, and downstream playback state can use decoder-provided metadata without inventing values.

## ADDED Requirements

### Requirement: Report decoder-known duration for a loaded local track

When a local audio file is loaded successfully and its decoder provides a finite duration, the player SHALL expose that duration to downstream consumers of the track-player interface.

#### Scenario: Duration is available during initial load

- **WHEN** a valid local audio file with known duration is loaded on Windows
- **THEN** the track-player state exposes a finite duration matching the decoder-provided duration

#### Scenario: Duration arrives after loading begins

- **WHEN** the local file initially loads without a duration and the decoder later reports a finite duration
- **THEN** the track-player state updates to that duration and emits the update to its duration consumers

### Requirement: Preserve a known duration across empty updates

The player SHALL retain the last finite duration for a loaded track when a later native state update omits duration or reports it as unavailable.

#### Scenario: A transient empty native update follows a known duration

- **WHEN** a track has exposed a finite duration and a subsequent native update contains no duration
- **THEN** the exposed duration remains the last known finite value

#### Scenario: A new track has no known duration

- **WHEN** a newly loaded track has not received a finite duration from its decoder
- **THEN** the player exposes an unknown duration rather than carrying over the previous track's duration or inventing a fallback value

### Requirement: Deliver duration updates safely on Windows

The Windows playback integration SHALL deliver duration changes through the supported Flutter application event boundary so duration consumers receive updates without platform-thread violations or lost events.

#### Scenario: Native duration notification is emitted

- **WHEN** the Windows decoder emits a duration change for the active local track
- **THEN** the application receives the corresponding duration update without a non-platform-thread channel error

#### Scenario: Duration remains genuinely unavailable

- **WHEN** the decoder cannot determine a duration for the active media
- **THEN** the player leaves duration unknown and continues loading or playback according to the existing lifecycle semantics

### Requirement: Preserve independent-track semantics

Duration state SHALL remain associated with the individual active track and SHALL NOT be represented as a single global project playback position or duration for all tracks.

#### Scenario: Multiple project tracks are loaded independently

- **WHEN** separate tracks have different durations
- **THEN** each track exposes its own duration and updating one track does not change another track's duration state
