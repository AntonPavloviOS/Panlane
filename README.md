# Panlane

[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswift.json)](https://swift.org) [![iOS](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fios.json)](https://developer.apple.com/ios/) [![SwiftUI](https://img.shields.io/badge/SwiftUI-007AFF?logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/) [![Xcode](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode.json)](https://developer.apple.com/xcode/) [![iOS CI](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) [![codecov](https://codecov.io/gh/AntonPavloviOS/Panlane/branch/main/graph/badge.svg)](https://codecov.io/gh/AntonPavloviOS/Panlane) [![SwiftLint](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswiftlint.json)](https://github.com/realm/SwiftLint) [![Release](https://img.shields.io/github/v/release/AntonPavloviOS/Panlane?include_prereleases&label=release)](https://github.com/AntonPavloviOS/Panlane/releases) [![License](https://img.shields.io/badge/License-All%20Rights%20Reserved-B91C1C)](LICENSE)

**Intelligent video reframing for iOS.**

Panlane is an iPhone app designed to transform landscape videos into
vertical 9:16 clips while keeping moving subjects in frame using
on-device object tracking.

> **Early development**
>
> Video import, validation, playback, interactive subject selection
> and on-device object tracking are implemented.
> Smooth automatic reframing is the next development milestone.

## Preview

<p align="center">
  <img src="docs/screenshots/home.png" width="280" alt="Panlane home screen" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/playback.png" width="280" alt="Original video playback with timeline controls" />
</p>

## Feedback & Contributions

Help improve Panlane by reporting bugs, suggesting features,
or sharing performance feedback.

[![Report a Bug](https://img.shields.io/badge/Report_a_Bug-D73A4A?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=bug_report.yml)
[![Request a Feature](https://img.shields.io/badge/Request_a_Feature-0075CA?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=feature_request.yml)
[![Report Performance Issue](https://img.shields.io/badge/Report_Performance_Issue-B7791F?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=performance_issue.yml)

## Overview

Traditional center cropping can leave moving subjects outside the
visible frame. Panlane aims to solve this by dynamically adjusting
the crop position throughout the video.

Users will be able to select a subject, preview the reframed video,
compare it with a standard center crop, and export a vertical clip.

All video processing is designed to run locally on the device,
without requiring a backend or third-party AI services.

## Current Features

### Video Import

- Video selection from the photo library
- Asynchronous file import with cancellation support
- Automatic temporary file cleanup
- Video metadata extraction and validation
- Orientation-aware video dimensions
- Error handling and retry support

### Video Playback

- Portrait and landscape video playback
- Original aspect ratio preservation
- Play, pause and replay controls
- Interactive timeline scrubbing
- Playback state restoration after seeking
- Automatic pause when the app becomes inactive

### Subject Selection and Object Tracking

- Interactive subject selection
- On-device object tracking using Apple Vision
- Frame-by-frame subject position analysis
- Asynchronous tracking with progress reporting
- Tracking cancellation support
- Tracking result visualization

### User Interface

- Adaptive SwiftUI layouts
- Reusable design system components
- Dynamic Type support
- Accessible playback controls
- Centralized localization using String Catalogs

## Architecture

Panlane follows a feature-based project structure with MVVM and
dependency injection.

| Module | Responsibility |
| --- | --- |
| App | Application entry point |
| DesignSystem | Colors, typography, spacing and reusable UI components |
| Home | Home screen, video selection and navigation |
| VideoImport | File management, metadata extraction and validation |
| VideoPlayback | Playback state, timeline controls and AVPlayer integration |
| ObjectTracking | Subject tracking, frame analysis and tracking results |
| Resources | Asset catalogs and localization |

### Engineering Decisions

- **State management** — Observable view models with explicit states
  for asynchronous operations and playback.
- **Concurrency** — Swift Concurrency with task cancellation and
  main actor isolation for UI state.
- **Dependency injection** — Protocol-based dependencies that support
  deterministic testing.
- **Resource management** — Automatic temporary file cleanup and
  explicit playback observer removal.
- **Privacy** — On-device video processing without external AI services.
- **Localization** — String Catalogs with generated type-safe symbols.
- **Code quality** — SwiftLint with strict CI validation and
  dedicated configuration for test code.
- **Continuous integration** — Automated linting, builds, unit tests
  and coverage reporting through GitHub Actions.

## Technology Stack

| Technology | Purpose | Status |
| --- | --- | --- |
| Swift 6 | Programming language | In use |
| SwiftUI | User interface and navigation | In use |
| UIKit | AVPlayerLayer integration | In use |
| PhotosUI | Video selection | In use |
| AVFoundation | Video processing and playback | In use |
| Core Media | Media timing and duration | In use |
| Vision | On-device object tracking | In use |
| Swift Concurrency | Asynchronous operations | In use |
| Observation | UI state management | In use |
| Swift Testing | Unit and integration tests | In use |
| SwiftLint 0.65.1 | Static analysis and code style validation | In use |
| Swift Package Manager | Dependency and build plugin management | In use |
| GitHub Actions | Continuous integration | In use |
| XCTest | UI automation tests | Planned |

## Development Environment

- Xcode 27.2.0
- Swift 6 language mode
- iOS 18.0 minimum deployment target
- iPhone

## Getting Started

1. Clone the repository.
2. Open `Panlane.xcodeproj` in Xcode.
3. Select the `Panlane` scheme.
4. Choose an iPhone simulator or a physical device.
5. Build and run using `⌘ + R`.
6. Tap **Choose video** and select a video from the photo library.

### Adding Videos to the Simulator

With the simulator running, use the following command to add a
video to its photo library.

```bash
xcrun simctl addmedia booted ~/Downloads/sample.mp4
```

Replace the file path with the location of your video.

## Testing

The project uses Swift Testing to verify video import, playback
and object tracking behavior.

### Test Metrics

| Metric | Baseline |
| --- | --- |
| Tests | 110 |
| Test suites | 15 |
| Xcode report coverage (Panlane.app) | 52.21% |
| Test framework | Swift Testing |

Metrics reflect the recorded CI baseline and may change
as the project evolves.

### Coverage Reporting

Panlane exports application-only line coverage from Xcode
result bundles to Cobertura XML for Codecov.

The exporter uses the Xcode coverage archive to collect
execution counts for individual source lines, excluding
test targets and non-executable lines.

Xcode's aggregate report and Codecov's source-line coverage
may differ because they use different aggregation methods.

Codecov provides project and patch coverage reports.
Coverage statuses are informational and do not block merges.

### Test Coverage

- Video metadata and orientation handling
- Temporary file lifecycle
- Import cancellation and retry behavior
- Concurrent import operations
- Playback state transitions
- Timeline scrubbing and boundary conditions
- Interrupted and cancelled seek operations
- Playback error handling
- Object tracking behavior

Controlled test doubles allow asynchronous operations to be
completed in a specific order, making race conditions reproducible
without relying on artificial delays.

Run the test suite in Xcode using `⌘ + U`.

### Running Tests from the Command Line

```bash
xcodebuild test \
  -project Panlane.xcodeproj \
  -scheme Panlane \
  -testPlan Panlane \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17e,OS=27.2' \
  -only-testing:PanlaneTests \
  -enableCodeCoverage YES \
  -parallel-testing-enabled NO \
  CODE_SIGNING_ALLOWED=NO
```

## Code Quality

Panlane uses SwiftLint to maintain consistent code style and
identify potential issues during development.

- SwiftLint 0.65.1 is pinned through Swift Package Manager.
- The build tool plugin is enabled for all application and test targets.
- Linting runs automatically during Xcode builds.
- Test-specific rules are defined in a nested configuration.
- CI runs SwiftLint in strict mode, treating warnings as errors.
- Local rule exceptions are limited to justified implementation details.

### Running SwiftLint from the Command Line

With SwiftLint 0.65.1 installed, run the following command
from the repository root:

```bash
swiftlint lint --strict
```

The root and nested configurations are discovered automatically.

## Continuous Integration

Panlane uses GitHub Actions to automatically validate code changes
before they are merged into the main branch.

### CI Pipeline

The workflow runs on pull requests targeting `main`, pushes
to `main`, and manual dispatch.

Two independent jobs run in parallel:

| Job | Responsibility |
| --- | --- |
| Lint | Strict SwiftLint validation across all Swift targets |
| Build & Test | Application build, unit tests, coverage reporting and Codecov upload |

| Configuration | Value |
| --- | --- |
| Runner | xcode-27 (ARM64) |
| Xcode | 27.2 |
| Simulator | iPhone 17e |
| Simulator OS | iOS 27.2 |
| Build configuration | Debug |
| Test target | PanlaneTests |
| Code coverage | Enabled |
| Code signing | Disabled |
| SwiftLint | 0.65.1 |
| Lint mode | Strict |
| Package resolution | Locked to Package.resolved |

The **Lint** job performs the following steps:

1. Checks out the repository.
2. Selects the required Xcode version.
3. Downloads the pinned SwiftLint release.
4. Verifies the installed SwiftLint version.
5. Runs strict lint validation with GitHub Actions annotations.

The **Build & Test** job performs the following steps:

1. Checks out the repository.
2. Selects the required Xcode version.
3. Verifies available simulators.
4. Builds the application and runs unit tests.
5. Generates a code coverage report.
6. Exports application line coverage to Cobertura XML.
7. Uploads coverage to Codecov using OIDC authentication.
8. Uploads test results and coverage reports as workflow artifacts.

### CI Artifacts

| Artifact | Description |
| --- | --- |
| test-results | Xcode test result bundle (`.xcresult`) |
| code-coverage | Code coverage report (`coverage.txt`) |

Workflow runs and downloadable artifacts are available in the
[Actions](https://github.com/AntonPavloviOS/Panlane/actions) tab.

### Branch Protection

The default branch is protected by a GitHub ruleset.

- Pull requests are required before merging.
- Both Lint and Build & Test status checks must pass.
- Branches must be up to date before merging.
- Review conversations must be resolved.
- Squash merging maintains a linear commit history.
- Force pushes and branch deletion are blocked.

### Continuous Delivery

Automated distribution through TestFlight is planned for a future
development milestone.

## Roadmap

- [x] Initial project setup
- [x] Project structure
- [x] Design system
- [x] Adaptive home screen
- [x] App icon
- [x] Localization infrastructure
- [x] Video import and validation
- [x] Video playback and timeline scrubbing
- [x] Interactive subject selection
- [x] On-device object tracking
- [x] GitHub Actions CI pipeline
- [x] SwiftLint integration and strict code quality checks
- [x] Automated unit testing
- [x] Code coverage reporting
- [x] Codecov integration
- [x] Branch protection
- [ ] Smooth automatic reframing
- [ ] Side-by-side crop comparison
- [ ] Vertical video export (9:16)
- [ ] Built-in sample video
- [ ] Performance optimization
- [ ] Automated UI testing
- [ ] Automated TestFlight distribution
- [ ] App Store release

## License

Copyright (c) 2026 Anton Pavlov. All rights reserved.

The source code is publicly available for viewing, educational
review, and professional evaluation.

See [LICENSE](LICENSE) for the full terms.
