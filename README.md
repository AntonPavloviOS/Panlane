<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/Panlane-Dark.webp">
  <img src="docs/assets/Panlane-Any.webp" width="104" height="104" alt="Panlane app icon">
</picture>

# Panlane

**Keep motion in frame.**<br>
Turn wide videos into vertical clips on your iPhone.<br>
Coming soon to the App Store.

[![iOS](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fios.json)](https://developer.apple.com/ios/) [![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswift.json)](https://swift.org) [![iOS CI](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) [![codecov](https://codecov.io/gh/AntonPavloviOS/Panlane/branch/main/graph/badge.svg)](https://codecov.io/gh/AntonPavloviOS/Panlane) [![Release](https://img.shields.io/github/v/release/AntonPavloviOS/Panlane?include_prereleases&label=release)](https://github.com/AntonPavloviOS/Panlane/releases)

<table align="center">
  <tr>
    <th>Overview</th>
    <th><a href="docs/architecture.md">Architecture</a></th>
    <th><a href="docs/testing.md">Testing</a></th>
    <th><a href="docs/performance.md">Performance</a></th>
    <th><a href="docs/automation.md">Automation</a></th>
    <th><a href="CONTRIBUTING.md">Contributing</a></th>
  </tr>
</table>

<a href="https://youtu.be/p6PaB9rBKpU"><img src="docs/assets/Panlane-Preview.webp" width="800" alt="Panlane keeps a motocross rider in frame as the format changes from 9:16 to 4:5 and 1:1"></a>

[Watch the full demo on YouTube](https://youtu.be/p6PaB9rBKpU)

</div>

A fixed center crop often cuts a moving subject out of the shot. Panlane follows the subject you choose and moves the crop with it. Everything runs on the iPhone, and your original video stays untouched.

## How it works

1. **Choose a video** from Photos or try the built-in sample.
2. **Select the subject** on any frame and adjust the box.
3. **Track it.** Apple Vision follows the subject frame by frame. If it disappears, Panlane looks for it and continues when it returns.
4. **Preview and export.** Switch between 9:16, 4:5 and 1:1, then save an MP4 to Photos.

```mermaid
flowchart LR
    Import --> Select --> Track --> Path[Camera path]
    Path --> Preview[Live preview]
    Path --> Export[MP4 export]
```

The preview and the export use the same camera path, so the saved clip matches what you saw.

## Features

| Feature | What it does |
| :-- | :-- |
| **Three formats** | Get 9:16, 4:5 and 1:1 from one tracking pass. |
| **Smooth camera** | A small dead zone filters jitter. Speed and acceleration limits soften every change of direction. |
| **Recovery** | Panlane recognizes a lost subject by its colors and pattern, and waits for several matches before it continues. |
| **Live timeline** | Frames follow your finger while you scrub. **Edit** brings back the same frame and box. |
| **Flexible export** | Auto picks the largest size that doesn't enlarge the crop. Fixed sizes are 720, 1080 and 2160 pixels wide. |
| **Private by design** | There are no accounts, ads, analytics or uploads. Photos access is add-only. |
| **Accessible** | VoiceOver can place and resize the selection. Layouts support Dynamic Type. |

<details>
<summary><strong>All features and export sizes</strong></summary>
<br>

**Import and playback**

- Panlane checks the video's metadata and accounts for its orientation.
- Cancel an import or retry after an error. Temporary files are removed automatically.
- Clips play with sound even when the iPhone is muted. The silent sample leaves music from other apps playing.
- Playback pauses when the app becomes inactive.

**Selection and tracking**

- Select a subject at any point in the clip. The part before it keeps the initial framing.
- Cancel tracking at any time.
- If the subject doesn't return, the player shows when tracking stopped and the crop stays at its last reliable position. Ambiguous matches never move it.

**Reframing**

- The crop is the largest area of the chosen format that fits inside the source frame.
- When a lost subject returns, the crop moves smoothly toward its new position.
- Seek, replay and switch formats without repeating the analysis.

**Export**

| Format | Auto for 3840 × 2160 | 720 px wide | 1080 px wide | 2160 px wide |
| --- | --- | --- | --- | --- |
| 9:16 | 1206 × 2144 | 720 × 1280 | 1080 × 1920 | 2160 × 3840 |
| 4:5 | 1728 × 2160 | 720 × 900 | 1080 × 1350 | 2160 × 2700 |
| 1:1 | 2160 × 2160 | 720 × 720 | 1080 × 1080 | 2160 × 2160 |

- The export sheet shows the output size and warns when it enlarges the crop.
- Audio stays in sync and ends with the last video frame.
- Compatible full-frame clips can keep their original encoding when no resizing or trimming is needed.
- Cancel while rendering or retry a failed export. If storage runs out or the app leaves the foreground, the message explains what to do.
- The screen stays on during import, tracking and export.

**Built-in sample**

- Tap **Try sample video** to watch a nine-second mountain drive without opening Photos. **Compare** shows a fixed center crop next to Auto Reframe.

</details>

## Engineering highlights

Built with Swift 6, SwiftUI, Vision, AVFoundation, PhotoKit and Swift Testing. The app has no third-party dependencies.

- **One camera path.** [ReframingTimeline](Panlane/Features/Reframing/Models/ReframingTimeline.swift) computes the crop for any timestamp. [VideoExportPlan](Panlane/Features/VideoExport/Models/VideoExportPlan.swift) turns the same geometry into AVFoundation ramps.
- **Single-pass tracking.** [AutomaticTracking](Panlane/Features/ObjectTracking/Recovery/AutomaticTracking.swift) reads the video once. While the subject is out of frame, Vision waits and a lighter search compares sampled frames.
- **Exact media time.** A paused player can report nanoseconds while an iPhone movie counts in 1/600 s. [SubjectSelection](Panlane/Features/SubjectSelection/Models/SubjectSelection.swift) moves the selection onto the video's clock, so tracking and export agree on every boundary.
- **Live scrubbing.** [FrameFollower](Panlane/Features/VideoPlayback/Services/FrameFollower.swift) finishes one seek before it starts the next, so frames keep up with a fast drag.
- **Safe cancellation.** [VideoExportViewModel](Panlane/Features/VideoExport/VideoExportViewModel.swift) ignores late results from cancelled exports and prevents duplicate saves.

[Architecture](docs/architecture.md) shows how the features fit together.

## Performance

Panlane scales 4K frames to 1080p before Vision analyzes them. On an iPhone 17 Pro that cut tracking time by about a third and halved peak memory.

| Metric | 4K frames | Scaled to 1080p | Change |
| --- | ---: | ---: | ---: |
| Median tracking time | 9.54 s | 6.17 s | **−35.3%** |
| Median export time | 4.42 s | 4.41 s | −0.2% |
| Peak app memory (Debug) | 196.6 MB | 95.1 MB | **−51.6%** |

[Performance](docs/performance.md) describes the test clip and how to repeat the measurements.

## Quality

[![Unit Tests](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Funit-tests.json)](docs/testing.md) [![Test Suites](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-suites.json)](docs/testing.md) [![Test Executions](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-executions.json)](docs/testing.md) [![Xcode Coverage](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode-coverage.json)](docs/testing.md)

Unit and integration tests cover import, playback, tracking, reframing and export. The export tests render a real MP4 and check that the subject stays near the center.

Every pull request must pass the unit tests, SwiftLint, SwiftFormat and [CodeStyle](Tools/CodeStyle), a custom SwiftSyntax tool that keeps declarations in order. See [Testing](docs/testing.md) and [Automation](docs/automation.md).

## Get started

You need Xcode 27.2 or later and an iPhone or simulator with iOS 18 or later.

```bash
git clone https://github.com/AntonPavloviOS/Panlane.git
cd Panlane
open Panlane.xcodeproj
```

Select the **Panlane** scheme and press `⌘R`. Trust the SwiftLint plugin when Xcode asks. To run on your own iPhone, choose your team in **Signing & Capabilities**.

<details>
<summary><strong>Add a video to the simulator</strong></summary>

```bash
xcrun simctl addmedia booted ~/Downloads/sample.mp4
```

</details>

## Support and feedback

- [Privacy Policy](https://antonpavlovios.github.io/Panlane/privacy/) and [Support & FAQ](https://antonpavlovios.github.io/Panlane/support/)
- [Report a bug](https://github.com/AntonPavloviOS/Panlane/issues/new?template=bug_report.yml), [request a feature](https://github.com/AntonPavloviOS/Panlane/issues/new?template=feature_request.yml) or [report a performance issue](https://github.com/AntonPavloviOS/Panlane/issues/new?template=performance_issue.yml)
- [Roadmap](https://github.com/users/AntonPavloviOS/projects/2)

## License

Copyright (c) 2026 Anton Pavlov. All rights reserved. The source code is available for viewing, educational review and professional evaluation. See [LICENSE](LICENSE) for the full terms.
