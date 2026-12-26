# <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/Panlane-Dark.webp"><img src="docs/assets/Panlane-Any.webp" width="48" height="48" align="absmiddle" alt=""></picture> Panlane

[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswift.json)](https://swift.org) [![iOS](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fios.json)](https://developer.apple.com/ios/) [![SwiftUI](https://img.shields.io/badge/SwiftUI-007AFF?logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/) [![Xcode](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode.json)](https://developer.apple.com/xcode/) [![iOS CI](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) [![codecov](https://codecov.io/gh/AntonPavloviOS/Panlane/branch/main/graph/badge.svg)](https://codecov.io/gh/AntonPavloviOS/Panlane) [![SwiftLint](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswiftlint.json)](https://github.com/realm/SwiftLint) [![Release](https://img.shields.io/github/v/release/AntonPavloviOS/Panlane?include_prereleases&label=release)](https://github.com/AntonPavloviOS/Panlane/releases) [![License](https://img.shields.io/badge/License-All%20Rights%20Reserved-B91C1C)](LICENSE)

**Intelligent video reframing for iOS.**

Panlane is a native iPhone application designed to transform landscape videos into vertical 9:16 clips while keeping moving subjects in frame using on-device object tracking.

> [!NOTE]
> Panlane is in active development. Video import, playback, interactive subject selection and on-device object tracking are implemented. Smooth automatic reframing is the next product milestone.

## Preview

<p align="center">
  <img src="docs/screenshots/home.png" width="250" alt="Panlane home screen">
  &nbsp;&nbsp;
  <img src="docs/screenshots/playback.png" width="250" alt="Video playback with interactive timeline">
</p>

<p align="center">
  <strong>Home Screen &nbsp;·&nbsp; Video Playback</strong>
</p>

<p align="center">
  <img src="docs/screenshots/subject-selection.webp" width="190" alt="Interactive subject selection">
  &nbsp;
  <img src="docs/screenshots/tracking-analysis.webp" width="190" alt="On-device subject tracking in progress">
  &nbsp;
  <img src="docs/screenshots/tracking-result.webp" width="190" alt="Object tracking result with bounding box visualization">
</p>

<p align="center">
  <strong>Subject Selection &nbsp;·&nbsp; Tracking Analysis &nbsp;·&nbsp; Tracking Result</strong>
</p>

## Overview

Traditional center cropping can leave moving subjects outside the visible frame. Panlane aims to solve this by dynamically adjusting the crop position throughout the video.

The intended workflow allows users to select a subject, preview the automatically reframed video, compare it with a standard center crop, and export a vertical clip.

All video processing is designed to run locally on the device, without requiring a backend or third-party AI services.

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

- Interactive subject selection with adjustable bounding boxes
- On-device object tracking using Apple Vision
- Frame-by-frame subject position analysis
- Asynchronous tracking with processing state feedback
- Tracking cancellation support
- Tracking result visualization during video playback
- Visualization of the successfully tracked time range

### User Interface

- Adaptive SwiftUI layouts
- Reusable design system components
- Dynamic Type support
- Accessible playback controls
- Centralized localization using String Catalogs

## Architecture

Panlane follows a feature-based architecture with MVVM and protocol-based dependency injection.

| Component | Responsibility |
| --- | --- |
| App | Application entry point |
| DesignSystem | Colors, typography, spacing and reusable UI components |
| Home | Home screen, video selection and navigation |
| VideoImport | File management, metadata extraction and validation |
| VideoPlayback | Playback state, timeline controls and AVPlayer integration |
| ObjectTracking | Subject tracking, frame analysis and tracking results |
| Resources | Asset catalogs and localization |

### Engineering Decisions

- **State management** — Observable view models with explicit states for asynchronous operations and playback.
- **Concurrency** — Swift Concurrency with task cancellation and main actor isolation for UI state.
- **Dependency injection** — Protocol-based dependencies that support deterministic testing.
- **Resource management** — Automatic temporary file cleanup and explicit playback observer removal.
- **Privacy** — On-device video processing without external AI services.
- **Accessibility** — Adaptive layouts, Dynamic Type and accessible playback controls.
- **Localization** — String Catalogs with generated type-safe symbols.
- **Code quality** — SwiftLint with strict CI validation and dedicated configuration for test code.
- **Continuous integration** — Automated linting, builds, unit tests and coverage reporting through GitHub Actions.

## Technology Stack

| Area | Technologies |
| --- | --- |
| Language & UI | Swift 6, SwiftUI, UIKit |
| Architecture & State | MVVM, Dependency Injection, Observation |
| Media Processing | AVFoundation, Core Media, AVPlayerLayer |
| Computer Vision | Apple Vision |
| Media Import | PhotosUI |
| Concurrency | Swift Concurrency, async/await, Task Cancellation |
| Testing | Swift Testing |
| Code Quality | SwiftLint |
| Coverage | Xcode Coverage, Codecov, Cobertura XML |
| Dependency Management | Swift Package Manager |
| Automation | GitHub Actions, Python, GitHub CLI |
| Localization | String Catalogs |
| Repository Management | GitHub Rulesets, Issue Forms, Pull Request Templates |

## Development Environment

- Xcode — version indicated by the badge above
- Swift 6 language mode
- Minimum iOS deployment target — indicated by the iOS badge
- Target device — iPhone

The project configuration and CI workflow are the source of truth for development environment versions.

## Getting Started

1. Clone the repository:

   ```bash
   git clone https://github.com/AntonPavloviOS/Panlane.git
   ```

2. Open `Panlane.xcodeproj` in Xcode.
3. Select the `Panlane` scheme.
4. Choose an iPhone simulator or a physical device.
5. Build and run using `⌘ + R`.
6. Tap **Choose video** and select a video from the photo library.

<details>
<summary><strong>Adding Videos to the Simulator</strong></summary>

With the simulator running, use the following command to add a video to its photo library:

```bash
xcrun simctl addmedia booted ~/Downloads/sample.mp4
```

Replace the file path with the location of your video.

</details>

## Testing & Coverage

Panlane uses Swift Testing to verify video import, playback and object tracking behavior.

Controlled test doubles allow asynchronous operations to be completed in a specific order, making race conditions reproducible without relying on artificial delays.

### Test Metrics

| Metric | Current Value |
| --- | --- |
| Unit tests | [![Unit Tests](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Funit-tests.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Test suites | [![Test Suites](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-suites.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Passed test executions | [![Test Executions](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-executions.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Xcode report coverage (Panlane.app) | [![Xcode Coverage](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode-coverage.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Test framework | Swift Testing |

Test metrics are automatically updated after successful unit test runs on the `main` branch.

Unit tests represent unique test cases, while passed test executions include individual parameterized test runs. UI tests and Python automation tests are excluded.

Current source-line coverage is also available through the Codecov badge and [Codecov dashboard](https://codecov.io/gh/AntonPavloviOS/Panlane).

<details>
<summary><strong>Test Coverage Areas</strong></summary>

- Video metadata and orientation handling
- Temporary file lifecycle
- Import cancellation and retry behavior
- Concurrent import operations
- Playback state transitions
- Timeline scrubbing and boundary conditions
- Interrupted and cancelled seek operations
- Playback error handling
- Object tracking behavior

</details>

<details>
<summary><strong>Coverage Reporting</strong></summary>

Panlane exports application-only line coverage from Xcode result bundles to Cobertura XML using a dedicated Python exporter.

The exporter collects execution counts for individual source lines, excluding test targets and non-executable lines.

Xcode's aggregate report and Codecov's source-line coverage may differ because they use different aggregation methods.

Codecov is integrated with GitHub to provide project and patch coverage reports directly within the pull request workflow.

Coverage statuses are informational and do not block merges.

</details>

<details>
<summary><strong>Running Tests Locally</strong></summary>

Run the test suite in Xcode using `⌘ + U`.

Alternatively, run the following command from the repository root:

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

Adjust the destination to match an installed simulator if necessary.

</details>

## Code Quality

Panlane uses SwiftLint to maintain consistent code style and identify potential issues during development.

- SwiftLint is pinned through Swift Package Manager.
- The build tool plugin is enabled for all application and test targets.
- Linting runs automatically during Xcode builds.
- Test-specific rules are defined in a nested configuration.
- CI runs SwiftLint in strict mode, treating warnings as errors.
- Local rule exceptions are limited to justified implementation details.

<details>
<summary><strong>Running SwiftLint Locally</strong></summary>

Install the SwiftLint version indicated by the badge above and run the following command from the repository root:

```bash
swiftlint lint --strict
```

The root and nested configurations are discovered automatically.

</details>

## Continuous Integration

Panlane uses GitHub Actions to automatically validate code changes on pull requests targeting `main`, pushes to `main`, and manual dispatch.

Two independent jobs run in parallel:

| Job | Responsibility |
| --- | --- |
| Lint | Strict SwiftLint validation across all Swift targets |
| Build & Test | Application build, unit tests, coverage reporting, Codecov upload and test metrics |

<details>
<summary><strong>CI Configuration</strong></summary>

| Configuration | Value |
| --- | --- |
| Runner | xcode-27 (ARM64) |
| Xcode | Defined in the CI workflow |
| Simulator | iPhone 17e |
| Simulator OS | iOS 27.2 |
| Build configuration | Debug |
| Test target | PanlaneTests |
| Code coverage | Enabled |
| Code signing | Disabled |
| SwiftLint | Pinned version |
| Lint mode | Strict |
| Package resolution | Locked to Package.resolved |

See the [CI workflow](.github/workflows/ci.yml) for the current configuration.

</details>

<details>
<summary><strong>Pipeline Execution</strong></summary>

### Lint

1. Check out the repository.
2. Select the required Xcode version.
3. Download the pinned SwiftLint release.
4. Verify the installed SwiftLint version.
5. Run strict lint validation with GitHub Actions annotations.

### Build & Test

1. Check out the repository.
2. Select the required Xcode version.
3. Verify available simulators.
4. Build the application and run unit tests.
5. Generate an Xcode coverage report.
6. Export application line coverage to Cobertura XML.
7. Upload coverage to Codecov using OIDC authentication.
8. Generate dynamic test metrics from the Xcode result bundle.
9. Publish test metrics on the main branch.
10. Upload test results and coverage reports as workflow artifacts.

</details>

<details>
<summary><strong>CI Artifacts</strong></summary>

| Artifact | Description |
| --- | --- |
| test-results | Xcode test result bundle (`.xcresult`) |
| code-coverage | Code coverage report (`coverage.txt`) |

Workflow runs and downloadable artifacts are available in the [Actions](https://github.com/AntonPavloviOS/Panlane/actions) tab.

</details>

## Repository Automation

Panlane uses dedicated automation workflows to reduce manual maintenance and keep repository metadata synchronized with the project configuration.

### Dynamic README Badges

| Badge | Source of Truth |
| --- | --- |
| Swift | Application build settings |
| iOS | Application deployment target |
| Xcode | CI workflow configuration |
| SwiftLint | Swift Package Manager lockfile |
| CI Status | GitHub Actions |
| Code Coverage | Codecov |
| Release | GitHub Releases |
| Unit Tests | Xcode test result bundle |
| Test Suites | Xcode test result bundle |
| Passed Test Executions | Xcode test result bundle |
| Xcode Coverage | Application coverage report |

The Swift, iOS, Xcode and SwiftLint badges are generated from project configuration and published as Shields.io-compatible JSON metadata.

<details>
<summary><strong>Badge Automation Workflow</strong></summary>

The dedicated [badge workflow](.github/workflows/badges.yml):

1. Runs automated tests for the version badge and test metrics generators.
2. Extracts versions from the project configuration.
3. Validates version formats and configuration consistency.
4. Generates JSON badge metadata.
5. Publishes changed metadata to a dedicated GitHub Gist on the main branch.

Pull requests validate the generator without publishing metadata.

The workflow avoids automated commits to the protected main branch and updates only metadata that has changed.

The generator and its automated tests are available in the [scripts](scripts/) directory.

</details>

<details>
<summary><strong>Test Metrics Automation</strong></summary>

The [test metrics generator](scripts/update_test_metrics.py) extracts metrics from existing Xcode result bundles without running additional application tests.

- Counts unique unit test cases and test suites.
- Counts passed executions, including parameterized test runs.
- Excludes UI tests and Python automation tests.
- Extracts application-only Xcode line coverage.
- Generates Shields.io-compatible JSON metadata.
- Publishes changed metrics to the existing GitHub Gist after successful test runs on the main branch.

Pull requests validate metric generation without publishing public metrics.

Publishing failures do not block CI, while metric generation failures are reported as CI errors.

The automation is implemented using Python's standard library and the existing GitHub CLI integration, without introducing application dependencies.

</details>

## Development Workflow

Panlane follows a pull request-based development workflow with automated validation and structured documentation.

### Branch Protection

The default branch is protected by a GitHub ruleset.

- Pull requests are required before merging.
- Both Lint and Build & Test status checks must pass.
- Branches must be up to date before merging.
- Review conversations must be resolved.
- Squash merging maintains a linear commit history.
- Force pushes and deletion of the protected branch are blocked.

### Pull Requests

A standardized [pull request template](.github/pull_request_template.md) provides a consistent structure for:

- Change summaries and related issues
- Screenshots and recordings for UI changes
- Testing and validation
- Accessibility considerations
- Performance impact
- Concurrency and cancellation behavior
- Documentation updates

### Issue Management

Structured GitHub Issue Forms are available for bug reports, feature requests and performance issues.

The forms help collect relevant information, reproduction steps, environment details and performance observations.

## Roadmap

<details open>
<summary><strong>Product Development</strong></summary>

- [x] Initial project setup
- [x] Feature-based project structure
- [x] Design system
- [x] Adaptive home screen
- [x] App icon
- [x] Localization infrastructure
- [x] Video import and validation
- [x] Video playback and timeline scrubbing
- [x] Interactive subject selection
- [x] On-device object tracking
- [x] Smooth automatic reframing
- [ ] Side-by-side crop comparison
- [ ] Vertical video export (9:16)
- [ ] Built-in sample video

</details>

<details>
<summary><strong>Engineering & Infrastructure</strong></summary>

- [x] GitHub Actions CI pipeline
- [x] SwiftLint integration and strict code quality checks
- [x] Automated unit testing
- [x] Code coverage reporting
- [x] Codecov integration
- [x] Branch protection
- [x] Automated README version badges
- [x] Automated badge generator tests
- [x] Structured GitHub Issue Forms
- [x] Standardized Pull Request Template
- [ ] Automated architecture visualization
- [ ] Automated dependency updates
- [x] Automated test metrics
- [ ] Performance testing and optimization
- [ ] Automated UI testing

</details>

<details>
<summary><strong>Distribution</strong></summary>

- [x] Initial GitHub pre-release
- [ ] Automated TestFlight distribution
- [ ] App Store release

</details>

## Feedback & Contributions

Help improve Panlane by reporting bugs, suggesting features or sharing performance feedback.

[![Report a Bug](https://img.shields.io/badge/Report_a_Bug-D73A4A?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=bug_report.yml)
[![Request a Feature](https://img.shields.io/badge/Request_a_Feature-0075CA?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=feature_request.yml)
[![Report Performance Issue](https://img.shields.io/badge/Report_Performance_Issue-B7791F?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=performance_issue.yml)

## License

Copyright (c) 2026 Anton Pavlov. All rights reserved.

The source code is publicly available for viewing, educational review and professional evaluation.

See [LICENSE](LICENSE) for the full terms.
