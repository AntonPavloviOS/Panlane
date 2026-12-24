# Panlane

[![iOS CI](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml)

**Intelligent video reframing for iOS.**

Panlane is an iPhone app designed to transform landscape videos into
vertical 9:16 clips while keeping moving subjects in frame using
on-device object tracking.

> **Early development**
>
> Video import, validation and playback are implemented.
> Interactive subject selection is the next development milestone.

## Preview

<p align="center">
  <img src="docs/screenshots/home.png" width="280" alt="Panlane home screen" />
  &nbsp;&nbsp;
  <img src="docs/screenshots/playback.png" width="280" alt="Original video playback with timeline controls" />
</p>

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
- **Localization** — String Catalogs with generated type-safe symbols.

## Technology Stack

| Technology | Purpose | Status |
| --- | --- | --- |
| Swift 6 | Programming language | In use |
| SwiftUI | User interface and navigation | In use |
| UIKit | AVPlayerLayer integration | In use |
| PhotosUI | Video selection | In use |
| AVFoundation | Video metadata and playback | In use |
| Core Media | Media timing and duration | In use |
| Swift Concurrency | Asynchronous operations | In use |
| Observation | UI state management | In use |
| Swift Testing | Unit and integration tests | In use |
| Vision | On-device object tracking | Planned |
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

The project uses Swift Testing to verify video import and playback
behavior.

Test coverage includes:

- Video metadata and orientation handling
- Temporary file lifecycle
- Import cancellation and retry behavior
- Concurrent import operations
- Playback state transitions
- Timeline scrubbing and boundary conditions
- Interrupted and cancelled seek operations
- Playback error handling

Controlled test doubles allow asynchronous operations to be
completed in a specific order, making race conditions reproducible
without relying on artificial delays.

Run the test suite in Xcode using `⌘ + U`.

## Roadmap

- [x] Initial project setup
- [x] Project structure
- [x] Design system
- [x] Adaptive home screen
- [x] App icon
- [x] Localization infrastructure
- [x] Video import and validation
- [x] Video playback and timeline scrubbing
- [ ] Interactive subject selection
- [ ] On-device object tracking
- [ ] Smooth automatic reframing
- [ ] Side-by-side crop comparison
- [ ] Vertical video export (9:16)
- [ ] Built-in sample video
- [ ] Performance optimization
- [ ] App Store release
