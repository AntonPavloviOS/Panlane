# Panlane

**Intelligent video reframing for iOS.**

Panlane is an iPhone app designed to transform landscape videos into
vertical 9:16 clips while keeping moving subjects in frame using
on-device object tracking.

> **Status:** Early development.
>
> The core design system and adaptive home screen are implemented.
> Video import and playback are the next development milestones.

## Preview

<p align="center">
  <img src="docs/screenshots/home.png" width="280" alt="Panlane home screen" />
</p>

## Overview

Traditional center cropping can leave moving subjects outside the
visible frame. Panlane aims to solve this by dynamically adjusting
the crop position throughout the video.

Users will be able to select a subject, preview the reframed video,
and export a vertical clip suitable for short-form video platforms.

All video processing is designed to run locally on the device,
without requiring a backend or third-party AI services.

## Planned Features

- Video import from the photo library
- Built-in sample video
- Interactive subject selection
- On-device object tracking
- Smooth automatic reframing
- Side-by-side crop comparison
- Vertical video export (9:16)

## Current and Planned Technologies

| Technology        | Purpose                         | Status  |
| ----------------- | ------------------------------- | ------- |
| Swift 6           | Programming language            | In use  |
| SwiftUI           | User interface                  | In use  |
| PhotosUI          | Video selection                 | Planned |
| AVFoundation      | Video processing and playback   | Planned |
| Vision            | Object tracking                 | Planned |
| Swift Concurrency | Asynchronous video processing   | Planned |
| Swift Testing     | Application unit tests          | Planned |
| XCTest            | User interface tests            | Planned |

## Development Environment

- Xcode 27.2.0
- Swift 6 language mode
- iOS 18.0 minimum deployment target

## Getting Started

1. Clone the repository.
2. Open `Panlane.xcodeproj` in Xcode.
3. Select the Panlane scheme.
4. Choose an iPhone simulator or a physical device.
5. Build and run using `⌘ + R`.

The current build displays the home screen.
Video selection and sample playback are not yet connected.

## Roadmap

- [x] Initial project setup
- [x] Project structure
- [x] Design system
- [x] Adaptive home screen
- [ ] Video import and playback
- [ ] Built-in sample video
- [ ] Interactive subject selection
- [ ] On-device object tracking
- [ ] Smooth automatic reframing
- [ ] Side-by-side crop comparison
- [ ] Vertical video export (9:16)
- [ ] Performance optimization
- [ ] App Store release
