## ADDED Requirements

### Requirement: Use a pinned owned fork for the Windows plugin source

The repository SHALL declare `third_party/just_audio_windows` as a Git
submodule whose URL is `https://github.com/hlgsdx/just_audio_windows.git`, and
the parent repository SHALL record the exact fork commit through its submodule
gitlink.

#### Scenario: Fresh checkout initializes the selected fork commit

- **WHEN** a contributor clones the repository and runs
  `git submodule update --init --recursive`
- **THEN** `third_party/just_audio_windows` exists and its checked-out commit
  matches the gitlink recorded by the parent repository

#### Scenario: Parent history identifies the Windows source update

- **WHEN** a Windows plugin source update is reviewed
- **THEN** the change identifies the fork commit being selected and does not
  silently replace the source with an unpinned remote branch

### Requirement: Resolve only the nested Windows package

Flutter dependency resolution SHALL use
`third_party/just_audio_windows/just_audio_windows` as the local path for
`just_audio_windows`. The repository SHALL continue to resolve `just_audio`
0.10.6 from its existing hosted source and SHALL NOT select sibling packages
from the fork as application dependencies.

#### Scenario: Pub resolves the Windows plugin after submodule initialization

- **WHEN** the submodule is initialized and `flutter pub get` is run
- **THEN** `just_audio_windows` resolves as a relative path dependency from the
  nested package and the dependency graph resolves successfully

#### Scenario: Stale sibling packages do not replace application dependencies

- **WHEN** the resolved dependency graph is inspected
- **THEN** `just_audio` remains hosted at version 0.10.6 and the fork's
  `just_audio`, `just_audio_web`, and other sibling package directories are not
  selected

### Requirement: Preserve the Windows patch in the selected fork commit

The selected fork commit SHALL contain the existing Windows duration and
platform-threading behavior required by the application, including native test
coverage for duration normalization/preservation and the plugin test target.
The parent repository SHALL not carry a second tracked copy of those plugin
sources.

#### Scenario: Fork commit contains the required native patch surface

- **WHEN** the selected fork commit is inspected before the parent gitlink is
  changed
- **THEN** the nested Windows package contains the duration-state,
  platform-task-dispatch, plugin integration, and focused native test changes
  required by the existing Windows-duration contract

#### Scenario: Windows build uses the fork-owned implementation

- **WHEN** the application Windows plugin is built from the initialized
  submodule
- **THEN** the build compiles the selected fork implementation and does not
  fall back to the hosted or previously flattened plugin source

### Requirement: Document and bootstrap the submodule dependency

The parent repository SHALL document submodule initialization, the selected
fork commit, package path, MIT license/attribution, update procedure,
verification commands, and rollback procedure. Contributor and CI bootstrap
flows SHALL initialize the submodule before running Flutter dependency
resolution.

#### Scenario: Fresh-clone bootstrap is documented and executable

- **WHEN** a contributor follows the repository bootstrap instructions from a
  fresh clone
- **THEN** submodule initialization completes before `flutter pub get`, and the
  Windows package path can be resolved without manually restoring tracked
  vendor files

#### Scenario: Fork update retains verification and rollback evidence

- **WHEN** the selected fork commit is updated
- **THEN** the documentation records the new commit, applicable Windows/native
  verification results, and the procedure for reverting to the prior source
  pointer

### Requirement: Keep unused fork siblings outside the application analysis scope

The parent repository SHALL exclude the submodule's unused sibling packages
from application Dart analysis and SHALL run application formatting checks only
against application-owned source directories. This exclusion SHALL NOT remove
the nested Windows package from the Flutter/CMake dependency path.

#### Scenario: Parent analysis ignores stale sibling packages

- **WHEN** `flutter analyze` runs after the submodule is initialized
- **THEN** it analyzes the application and its selected infrastructure package
  without reporting diagnostics from the fork's unused sibling packages

#### Scenario: CI formatting does not rewrite the fork monorepo

- **WHEN** the CI formatting check runs
- **THEN** it checks `lib`, `test`, and `tool` without formatting or requiring
  unrelated Dart files in the submodule to match the application's style
