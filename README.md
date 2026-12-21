# Panlane

Intelligent video reframing for iOS.

Panlane is an iPhone app designed to transform landscape videos
into vertical clips while keeping moving subjects in frame
using on-device object tracking.

> Currently in early development.

## Overview

Traditional center cropping can leave moving subjects outside
the visible frame. Panlane aims to solve this by dynamically
adjusting the crop position throughout the video.

All video processing is designed to run locally on the device,
without requiring a backend or third-party AI services.

## Planned Features

- Video import from the photo library
- Interactive subject selection
- On-device object tracking
- Smooth automatic reframing
- Side-by-side crop comparison
- Vertical video export (9:16)

## Technology Stack

| Technology | Purpose |
|------------|---------|
| Swift 6 | Programming language |
| SwiftUI | User interface |
| AVFoundation | Video processing and playback |
| Vision | Object tracking |
| Swift Concurrency | Asynchronous operations |
| Swift Testing | Unit testing |
| XCTest | UI testing |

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

## Roadmap

- [x] Initial project setup
- [ ] UI and design system
- [ ] Video import and playback
- [ ] Object tracking
- [ ] Automatic reframing
- [ ] Video export
- [ ] Performance optimization
- [ ] App Store release
