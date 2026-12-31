<table align="center">
  <tr>
    <th><a href="../README.md">Overview</a></th>
    <th>Architecture</th>
    <th><a href="testing.md">Testing</a></th>
    <th><a href="performance.md">Performance</a></th>
    <th><a href="automation.md">Automation</a></th>
    <th><a href="../CONTRIBUTING.md">Contributing</a></th>
  </tr>
</table>

# Architecture

Panlane uses feature folders, MVVM and protocol-based dependency injection. Features depend on each other in one direction only.

```mermaid
flowchart TD
    App --> Home
    Home --> SampleVideo --> Editor
    Home --> Editor
    Editor --> VideoPlayback --> Reframing
    Editor --> VideoExport --> Reframing
    Reframing --> ObjectTracking
    ObjectTracking --> SubjectSelection
    ObjectTracking --> VideoImport
```

An arrow points from a feature to the one it uses. A feature can also use anything further down its path. `Shared`, `DesignSystem` and `Diagnostics` are available to all of them.

## Folders

| Folder | Responsibility |
| --- | --- |
| [App](../Panlane/App) | Application entry point |
| [Shared](../Panlane/Shared) | Temporary files, progress, website links and advice after failures |
| [DesignSystem](../Panlane/DesignSystem) | Typography, spacing and reusable UI components |
| [Diagnostics](../Panlane/Diagnostics) | Signposts for Instruments and error causes in the device log |
| [Resources](../Panlane/Resources) | Asset catalogs, localization and sample media |
| [Home](../Panlane/Features/Home) | Home screen, video selection and navigation |
| [Editor](../Panlane/Features/Editor) | Editing flow that combines selection, tracking, reframing and export |
| [SampleVideo](../Panlane/Features/SampleVideo) | Built-in clip, saved car positions and the comparison demo |
| [VideoPlayback](../Panlane/Features/VideoPlayback) | Playback state, timeline controls and AVPlayer integration |
| [VideoExport](../Panlane/Features/VideoExport) | Video composition, MP4 rendering and saving to Photos |
| [Reframing](../Panlane/Features/Reframing) | Aspect ratios, crop geometry, camera motion and preview |
| [ObjectTracking](../Panlane/Features/ObjectTracking) | Frame decoding, Vision tracking and recovery after a loss |
| [SubjectSelection](../Panlane/Features/SubjectSelection) | Selection gestures and mapping between player and video coordinates |
| [VideoImport](../Panlane/Features/VideoImport) | File transfer, metadata and validation |

Inside a feature, screens and view models stay at the top level. Views go to `Components`, data types and errors to `Models`, and media processing to `Services`.

## Engineering decisions

### Media

- **One camera path.** [ReframingTimeline](../Panlane/Features/Reframing/Models/ReframingTimeline.swift) computes the crop position for any timestamp. [VideoExportPlan](../Panlane/Features/VideoExport/Models/VideoExportPlan.swift) uses the same geometry to build AVFoundation transform ramps.
- **Single-pass tracking.** [AutomaticTracking](../Panlane/Features/ObjectTracking/Recovery/AutomaticTracking.swift) keeps reading the video while the subject is out of frame. Vision waits, and [SubjectAppearance](../Panlane/Features/ObjectTracking/Recovery/SubjectAppearance.swift) compares sampled frames with the subject's colors and pattern.
- **Exact media time.** A paused player can report nanoseconds while an iPhone movie counts in 1/600 s, and Core Media rounds their sum. [SubjectSelection](../Panlane/Features/SubjectSelection/Models/SubjectSelection.swift) moves the selection onto the video's clock, so tracking and export agree on every boundary.
- **Live scrubbing.** [FrameFollower](../Panlane/Features/VideoPlayback/Services/FrameFollower.swift) finishes one seek before it starts the next, so frames keep up with a fast drag. The crop and the tracking box use the time of the frame on screen.

### App

- **State.** Observable view models describe playback and long operations with explicit states.
- **Concurrency.** UI state stays on the main actor. Media work runs off it and supports cancellation.
- **Export cancellation.** [VideoExportViewModel](../Panlane/Features/VideoExport/VideoExportViewModel.swift) ignores late results from cancelled exports. Once Photos starts saving a file, the app waits for the result and prevents duplicate saves.
- **Dependency injection.** Services sit behind protocols, so tests can replace them with controlled doubles.
- **Temporary files.** [TemporaryVideoStore](../Panlane/Shared/TemporaryVideoStore.swift) gives every operation its own folder and removes abandoned files at launch.
- **Localization.** String Catalogs generate type-safe symbols for every text.
- **Accessibility.** Layouts adapt to Dynamic Type. Playback and selection have VoiceOver controls.

## Technologies

| Area | Technologies |
| --- | --- |
| Language and UI | Swift 6, SwiftUI, UIKit, Observation |
| Media | AVFoundation, Core Media, Vision |
| Photos | PhotosUI, PhotoKit |
| Testing | Swift Testing, XCTest for UI tests |
| Tooling | SwiftLint, SwiftFormat, SwiftSyntax, Swift Package Manager |
| Automation | GitHub Actions, Codecov, Python |
