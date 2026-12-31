# <picture><source media="(prefers-color-scheme: dark)" srcset="docs/assets/Panlane-Dark.webp"><img src="docs/assets/Panlane-Any.webp" width="48" height="48" align="absmiddle" alt=""></picture> Panlane

[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswift.json)](https://swift.org) [![iOS](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fios.json)](https://developer.apple.com/ios/) [![SwiftUI](https://img.shields.io/badge/SwiftUI-007AFF?logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/) [![Xcode](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode.json)](https://developer.apple.com/xcode/) [![iOS CI](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) [![codecov](https://codecov.io/gh/AntonPavloviOS/Panlane/branch/main/graph/badge.svg)](https://codecov.io/gh/AntonPavloviOS/Panlane) [![SwiftLint](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswiftlint.json)](https://github.com/realm/SwiftLint) [![SwiftFormat](https://img.shields.io/badge/SwiftFormat-0.64.8-brightgreen)](https://github.com/nicklockwood/SwiftFormat) [![Release](https://img.shields.io/github/v/release/AntonPavloviOS/Panlane?include_prereleases&label=release)](https://github.com/AntonPavloviOS/Panlane/releases) [![Roadmap](https://img.shields.io/badge/Roadmap-GitHub%20Projects-8250DF?logo=github&logoColor=white)](https://github.com/users/AntonPavloviOS/projects/2) [![License](https://img.shields.io/badge/License-All%20Rights%20Reserved-B91C1C)](LICENSE)

**Intelligent video reframing for iOS.**

Panlane follows a subject you select and reframes your video for **9:16, 4:5 or 1:1**. Preview each crop on your iPhone and save an MP4 to Photos. Tracking, reframing and export all run on the device.

[Development Roadmap](https://github.com/users/AntonPavloviOS/projects/2) · [Releases](https://github.com/AntonPavloviOS/Panlane/releases) · [CI Pipeline](https://github.com/AntonPavloviOS/Panlane/actions) · [Code Coverage](https://codecov.io/gh/AntonPavloviOS/Panlane)

[![Panlane keeps a motocross rider in frame as the aspect ratio changes](docs/assets/Panlane-Preview.gif)](https://youtu.be/p6PaB9rBKpU)

[Watch the full demo on YouTube](https://youtu.be/p6PaB9rBKpU)

## Overview

A fixed center crop can cut a moving subject out of the shot. Panlane uses Apple Vision to track the subject forward from the frame you choose. It turns those positions into a smooth camera path for the selected aspect ratio.

The preview and the exported video share that path. If you select a subject halfway through a clip, the first half keeps the initial framing. If tracking ends early, the crop holds its last reliable position while the video continues to the end.

## Current Features

### Built-in Sample Video

Tap **Try sample video** to play a nine-second drive through the mountains without opening Photos. In **Compare**, watch the car leave the fixed center crop on the left while **Auto Reframe** follows it on the right. Tap **9:16** to see the result on its own. Tap the active ratio to change it, then return to **Compare** to see both crops in that format.

The sample bundles a landscape video and the car’s bounds for each frame. Panlane computes the crop during playback using the same camera motion as for personal videos. **Choose video** uses Vision to track your selection and lets you export the result.

### Video Import

- Choose a video from Photos. Panlane checks its metadata and accounts for its orientation.
- Cancel an import or retry after an error. Panlane cleans up temporary files automatically.

### Video Playback

- Play, pause and replay portrait or landscape videos at their original aspect ratio.
- Scrub through the timeline and watch the frames as you drag. The player resumes only if the video was playing before you started seeking.
- Hear the clip even when the iPhone is muted. The silent sample leaves music from other apps playing.
- Playback pauses automatically when the app becomes inactive.

### Subject Selection and Object Tracking

- Select a subject at a specific playback time and adjust the bounding box.
- Track the subject frame by frame with Vision. You can cancel while analysis is running.
- Return from the preview with **Edit**. Panlane restores the frame and the box, so you only adjust what you need.
- Follow the tracking box during playback. If Panlane loses the subject, the player shows when tracking stopped.
- If the subject disappears, Panlane looks for its colors and visual pattern across the frame. Tracking resumes automatically after several consistent matches. Ambiguous matches leave the last reliable crop in place.

### Automatic Reframing

- Panlane fits the largest possible **9:16**, **4:5** or **1:1** crop inside the source frame. Changing the format recalculates camera motion from the existing tracking data.
- A small dead zone filters jitter. Speed and acceleration limits smooth out changes in direction.
- During a gap the box stays hidden. When the subject returns, the crop moves smoothly toward its new position.
- You can seek, replay and switch modes without repeating the analysis.

### Video Export

**Auto** chooses the largest even dimensions that fit the crop without enlarging it, up to 2160 pixels wide. The table shows Auto for a landscape 4K source alongside the three fixed sizes.

| Format | Auto for 3840 × 2160 | 720 px wide | 1080 px wide | 2160 px wide |
| --- | --- | --- | --- | --- |
| 9:16 | 1206 × 2144 | 720 × 1280 | 1080 × 1920 | 2160 × 3840 |
| 4:5 | 1728 × 2160 | 720 × 900 | 1080 × 1350 | 2160 × 2700 |
| 1:1 | 2160 × 2160 | 720 × 720 | 1080 × 1080 | 2160 × 2160 |

- The export sheet shows output dimensions and warns when the selected size enlarges the crop. After saving, it shows the finished file size when available.
- Panlane saves a new MP4 and leaves the source intact. Compatible full-frame clips can keep their original encoding when the export requires no resizing or trimming.
- Panlane keeps the source audio in sync and trims any audio that extends past the last video frame.
- Cancel while rendering, retry a failed export or open Settings if Photos access is denied. If the iPhone runs out of storage or the app leaves the foreground, the message says how to fix it.
- The screen stays on while Panlane imports, tracks or exports a video.
- Panlane requests add-only access to Photos when you save a video.

### User Interface

- Adaptive SwiftUI layouts with reusable components and Dynamic Type support
- Accessible playback controls
- Centralized localization using String Catalogs

## Architecture

Panlane follows a feature-based architecture with MVVM and protocol-based dependency injection.

| Component | Responsibility |
| --- | --- |
| App | Application entry point |
| Shared | Temporary files, progress, website links and advice after failures |
| DesignSystem | Colors, typography, spacing and reusable UI components |
| Home | Home screen, video selection and navigation |
| Editor | Editing flow that combines selection, tracking, reframing and export |
| VideoImport | File management, metadata extraction and validation |
| VideoPlayback | Playback state, timeline controls and AVPlayer integration |
| SubjectSelection | Selection gestures and mapping between player and video coordinates |
| ObjectTracking | Frame decoding, Vision tracking and detection of tracking loss |
| Reframing | Aspect ratios, crop geometry, camera motion and preview |
| VideoExport | Video composition, MP4 rendering and saving to Photos |
| SampleVideo | Bundled playback, frame bounds and the comparison demo |
| Diagnostics | Signposts for Instruments and error causes in the device log |
| Resources | Asset catalogs, localization and sample media |

Each feature keeps its screens and view models at the top level, with views in `Components`, data types and errors in `Models`, and media processing in `Services`. Dependencies between features point one way.

### Engineering Decisions

- **Shared crop path** — [ReframingTimeline](Panlane/Features/Reframing/Models/ReframingTimeline.swift) computes the crop position at a given video timestamp. [VideoExportPlan](Panlane/Features/VideoExport/Models/VideoExportPlan.swift) uses the same preview geometry to generate AVFoundation transform ramps.
- **Exact media time** — A paused player can report nanoseconds while an iPhone movie counts in 1/600 s, and Core Media rounds their sum. [SubjectSelection](Panlane/Features/SubjectSelection/Models/SubjectSelection.swift) moves the selection onto the video clock, so tracking and export agree on every boundary.
- **Live scrubbing** — [FrameFollower](Panlane/Features/VideoPlayback/Services/FrameFollower.swift) finishes one seek before it starts the next, so frames keep up with a fast drag. The crop and the tracking box use the time of the frame on screen.
- **Export cancellation** — [VideoExportViewModel](Panlane/Features/VideoExport/VideoExportViewModel.swift) ignores late results from cancelled exports. Once Photos starts saving a file, the app waits for the result and prevents duplicate saves.
- **State management** — Observable view models with explicit states for asynchronous operations and playback.
- **Concurrency** — Swift Concurrency with task cancellation and main actor isolation for UI state.
- **Dependency injection** — Protocol-based dependencies that support deterministic testing.
- **Resource management** — Automatic temporary file cleanup and explicit playback observer removal.
- **Privacy** — On-device video processing without external AI services.
- **Accessibility** — Adaptive layouts, Dynamic Type and accessible playback controls.
- **Localization** — String Catalogs with generated type-safe symbols.
- **Code quality** — SwiftLint for static analysis, SwiftFormat for consistent formatting, and a custom SwiftSyntax-based tool for declaration organization.
- **Developer tooling** — A standalone, independently tested CodeStyle package that organizes declarations, generates MARK sections and preserves stored property order.
- **Continuous integration** — Automated linting, builds, unit tests and coverage reporting through GitHub Actions.

## Technology Stack

| Area | Technologies |
| --- | --- |
| Language & UI | Swift 6, SwiftUI, UIKit |
| Architecture & State | MVVM, Dependency Injection, Observation |
| Media Processing | AVFoundation, Core Media, AVPlayerLayer |
| Computer Vision | Apple Vision |
| Photo Library | PhotosUI, PhotoKit |
| Concurrency | Swift Concurrency, async/await, Task Cancellation |
| Testing | Swift Testing, XCTest for UI tests |
| Code Quality | SwiftLint, SwiftFormat |
| Developer Tooling | SwiftSyntax, SwiftParser, Custom CodeStyle CLI |
| Coverage | Xcode Coverage, Codecov, Cobertura XML |
| Dependency Management | Swift Package Manager |
| Automation | GitHub Actions, Python, GitHub CLI |
| Localization | String Catalogs |
| Repository Management | GitHub Projects, GitHub Rulesets, Issue Forms, Pull Request Templates |

## Development Environment

- Xcode — version indicated by the badge above
- Swift 6 language mode
- Minimum iOS deployment target — indicated by the iOS badge
- Target device — iPhone

The project configuration and CI workflow are the source of truth for development environment versions.

## Getting Started

1. Clone the repository with Git.

   ```bash
   git clone https://github.com/AntonPavloviOS/Panlane.git
   ```

2. Open `Panlane.xcodeproj` in Xcode.
3. Select the `Panlane` scheme.
4. Choose an iPhone simulator or a physical device.
5. Build and run using `⌘ + R`.
6. Tap **Choose video** and select a clip from Photos.
7. Pause on a clear frame, select the subject and tap **Track subject**.
8. Play the preview. Keep **9:16** or tap the selected ratio to choose **4:5** or **1:1**.
9. Tap **Export**, choose a quality or keep **Auto**, then tap **Save to Photos**. Allow Panlane to add videos if prompted.

<details>
<summary><strong>Adding Videos to the Simulator</strong></summary>

With the simulator running, add a local video to its photo library using `simctl`.

```bash
xcrun simctl addmedia booted ~/Downloads/sample.mp4
```

Replace the file path with the location of your video.

</details>

## On-Device Performance

Panlane downscales 4K UHD frames to 1080p for on-device subject tracking with Vision, reducing the input pixel count by 75%. Appearance sampling and export continue to use the original video.

### Benchmark Results

Both builds used the same 4K HEVC clip (3840 × 2160, 59.97 fps, about 13 seconds) and a 9:16 export at 1080 × 1920. Measurements were taken on an **iPhone 17 Pro** running **iOS 27.3.1** with **Xcode 27.2**.

| Metric | Before | After | Change |
| --- | ---: | ---: | ---: |
| Median tracking time | 9.54 s | 6.17 s | **−35.3%** |
| Median export time | 4.42 s | 4.41 s | −0.2% |
| Peak app memory (Debug) | 196.6 MB | 95.1 MB | **−51.6%** |

Instruments recorded timings using **Profile (Release)**. Each median covers three edits after one warm-up. Export time excludes saving to Photos. Xcode recorded peak memory in a separate **Run (Debug)** session of three consecutive edits per build.

[Performance profiling methodology](docs/performance.md)

## Testing & Coverage

Panlane uses Swift Testing for unit and integration tests across import, playback, tracking, reframing and export.

The [export integration tests](PanlaneTests/Features/VideoExport/VideoExportServiceTests.swift) render a short clip and inspect the actual MP4. They check that a moving marker stays near the center at the beginning, middle and end of the clip. A fixed center crop would miss the marker near both ends. A second test checks the display resolution and frame rate of a rotated 4K60 clip.

Controlled test doubles let tests finish asynchronous operations in a specific order. For example, a [cancellation test](PanlaneTests/Features/VideoExport/VideoExportViewModelTests.swift) finishes a cancelled export after a successful retry and verifies that only the second file reaches Photos.

### Test Metrics

| Metric | Current Value |
| --- | --- |
| Unit tests | [![Unit Tests](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Funit-tests.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Test suites | [![Test Suites](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-suites.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Passed test executions | [![Test Executions](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-executions.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Xcode report coverage (Panlane.app) | [![Xcode Coverage](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode-coverage.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Test framework | Swift Testing |

Test metrics are automatically updated after successful unit test runs on the `main` branch.

Unit tests represent unique test cases, while passed test executions include individual parameterized test runs. UI tests, CodeStyle unit tests and Python automation tests are excluded.

Current source-line coverage is also available through the Codecov badge and [Codecov dashboard](https://codecov.io/gh/AntonPavloviOS/Panlane).

<details>
<summary><strong>Test Coverage Areas</strong></summary>

- Video metadata and orientation handling
- Temporary file lifecycle
- Import cancellation and retry behavior
- Concurrent import operations
- Playback state transitions
- Timeline scrubbing, live preview frames and boundary conditions
- Selection times that do not fit the video clock
- Interrupted and cancelled seek operations
- Playback error handling
- Forward tracking, confidence loss and partial tracking results
- 9:16, 4:5 and 1:1 crop geometry, motion smoothing and playback boundaries
- Preview and export framing across video orientations
- Rendered MP4 dimensions, frame rate, duration and audio trimming
- Photos permission denial, cancellation, retry and duplicate save prevention
- Advice for full storage and interrupted work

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

To run only the `PanlaneTests` target with coverage, use `xcodebuild` from the repository root.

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

Panlane uses three complementary tools to maintain consistent, readable and maintainable Swift code.

| Tool | Responsibility |
| --- | --- |
| SwiftLint | Static analysis and lint rule enforcement |
| SwiftFormat | Consistent source code formatting |
| CodeStyle | Syntax-aware declaration organization and MARK sections |

### Custom CodeStyle Tool

CodeStyle is a standalone Swift package built with SwiftSyntax and SwiftParser, located in [Tools/CodeStyle](Tools/CodeStyle).

- Syntax-aware declaration classification and organization.
- Automatic generation of MARK sections.
- Dedicated handling of SwiftUI views and previews.
- Support for Swift Testing and XCTest declarations.
- Preservation of existing domain-specific MARK sections.
- Protection of stored property declaration order.
- Preview, lint and fix execution modes.
- Idempotent transformations covered by automated tests.

The tool is independently tested and is not linked to the application.

### Quality Enforcement

- SwiftLint runs automatically during Xcode builds.
- SwiftFormat and CodeStyle can be applied locally before submitting a pull request.
- CI validates formatting, declaration organization and strict lint rules.
- CodeStyle unit tests run independently of application tests.
- CI checks source files without modifying them.
- Test-specific SwiftLint rules are defined in a nested configuration.

See the [Swift Code Style Guide](STYLE_GUIDE.md) for formatting rules, declaration ordering and local development commands.

<details>
<summary><strong>Running Quality Checks Locally</strong></summary>

Run the following commands from the repository root using the pinned tool versions.

```bash
swiftlint lint --strict

swiftformat Panlane PanlaneTests PanlaneUITests --lint

swift run --package-path Tools/CodeStyle CodeStyle \
  --lint Panlane PanlaneTests PanlaneUITests

swift test --package-path Tools/CodeStyle
```

</details>

## Continuous Integration

Panlane uses GitHub Actions to automatically validate code changes on pull requests targeting `main`, pushes to `main`, and manual dispatch.

The lint and build jobs run in parallel.

| Job | Responsibility |
| --- | --- |
| Lint | Strict SwiftLint validation, SwiftFormat validation, CodeStyle unit tests and declaration organization checks |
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
| SwiftLint | 0.65.1 |
| SwiftFormat | 0.64.8 |
| SwiftSyntax | 604.0.0 |
| CodeStyle | Standalone Swift package |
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
6. Build SwiftFormat from the pinned release.
7. Verify the installed SwiftFormat version.
8. Validate Swift source formatting.
9. Build and run CodeStyle unit tests.
10. Validate declaration organization without modifying source files.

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

The [badge workflow](.github/workflows/badges.yml) generates and publishes version metadata.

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
- Excludes UI tests, CodeStyle unit tests and Python automation tests.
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

Use the [pull request template](.github/pull_request_template.md) to document each change.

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

### Project Management

Panlane uses GitHub Projects as a centralized development board for feature planning, prioritization and progress tracking.

**Backlog → Ready → In Progress → In Review → Done**

- Centralized backlog and feature prioritization
- Issue-driven development with linked pull requests
- Automated status transitions through GitHub Projects workflows
- Transparent tracking of development progress

[![Explore the Roadmap](https://img.shields.io/badge/Explore_the_Roadmap-8250DF?style=for-the-badge&logo=github&logoColor=white)](https://github.com/users/AntonPavloviOS/projects/2)

## Roadmap

Panlane is approaching its initial App Store release. Core functionality is implemented, with development now focused on final validation, polish and release preparation.

Upcoming features, priorities and development progress are tracked on the [Panlane Roadmap](https://github.com/users/AntonPavloviOS/projects/2).

The checklists below summarize major product, engineering and distribution milestones.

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
- [x] Switch between Original and the selected crop without repeating tracking
- [x] Preview and export 9:16, 4:5 and 1:1 videos
- [x] Side-by-side comparison of automatic and fixed center crops (sample only)
- [x] Built-in sample video
- [x] Automatically find the selected subject again after tracking loss

</details>

<details>
<summary><strong>Engineering & Infrastructure</strong></summary>

- [x] GitHub Actions CI pipeline
- [x] SwiftLint integration and strict code quality checks
- [x] SwiftFormat integration
- [x] Custom SwiftSyntax-based code style tooling
- [x] Automated declaration organization
- [x] CodeStyle unit tests
- [x] Swift code style documentation
- [x] Automated formatting and organization checks in CI
- [x] Automated unit testing
- [x] Code coverage reporting
- [x] Codecov integration
- [x] Branch protection
- [x] Automated README version badges
- [x] Automated badge generator tests
- [x] Structured GitHub Issue Forms
- [x] Standardized Pull Request Template
- [x] GitHub Projects development board
- [x] Automated project status workflows
- [x] Feature prioritization and issue tracking
- [ ] Automated architecture visualization
- [ ] Automated dependency updates
- [x] Automated test metrics
- [ ] Performance testing and optimization
- [ ] Automated UI testing

</details>

<details>
<summary><strong>Distribution</strong></summary>

- [x] Initial GitHub pre-release
- [x] Privacy Policy and Support pages
- [ ] Automated TestFlight distribution
- [ ] App Store release

</details>

## Privacy & Support

Panlane is designed with privacy in mind. Video processing,
subject tracking and reframing are performed entirely on-device,
without uploading media to external servers.

- [Privacy Policy](https://antonpavlovios.github.io/Panlane/privacy/)
- [Support & FAQ](https://antonpavlovios.github.io/Panlane/support/)

## Feedback & Contributions

Help improve Panlane by reporting bugs, suggesting features or sharing performance feedback.

[![Report a Bug](https://img.shields.io/badge/Report_a_Bug-D73A4A?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=bug_report.yml)
[![Request a Feature](https://img.shields.io/badge/Request_a_Feature-0075CA?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=feature_request.yml)
[![Report Performance Issue](https://img.shields.io/badge/Report_Performance_Issue-B7791F?style=for-the-badge&logo=github&logoColor=white)](https://github.com/AntonPavloviOS/Panlane/issues/new?template=performance_issue.yml)

## License

Copyright (c) 2026 Anton Pavlov. All rights reserved.

The source code is publicly available for viewing, educational review and professional evaluation.

See [LICENSE](LICENSE) for the full terms.
