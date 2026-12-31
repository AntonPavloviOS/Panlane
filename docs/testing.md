<table align="center">
  <tr>
    <th><a href="../README.md">Overview</a></th>
    <th><a href="architecture.md">Architecture</a></th>
    <th>Testing</th>
    <th><a href="performance.md">Performance</a></th>
    <th><a href="automation.md">Automation</a></th>
    <th><a href="../CONTRIBUTING.md">Contributing</a></th>
  </tr>
</table>

# Testing

Panlane uses Swift Testing for unit and integration tests, and XCTest for UI tests.

| Metric | Current value |
| --- | --- |
| Unit tests | [![Unit Tests](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Funit-tests.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Test suites | [![Test Suites](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-suites.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Passed test executions | [![Test Executions](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Ftest-executions.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |
| Xcode report coverage (Panlane.app) | [![Xcode Coverage](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode-coverage.json)](https://github.com/AntonPavloviOS/Panlane/actions/workflows/ci.yml) |

The numbers update after each successful run on `main`. Unit tests count unique test cases, and executions count every run of a parameterized test. UI tests, CodeStyle tests and Python tests are not included.

## How the tests work

- **Real exports.** The [export integration tests](../PanlaneTests/Features/VideoExport/VideoExportServiceTests.swift) render a short clip and inspect the actual MP4. A moving marker must stay near the center at the beginning, middle and end. A fixed center crop would miss it near both ends.
- **Controlled order.** Test doubles finish asynchronous operations in a chosen order. For example, a [cancellation test](../PanlaneTests/Features/VideoExport/VideoExportViewModelTests.swift) finishes a cancelled export after a successful retry and checks that only the second file reaches Photos.
- **Exact time.** The [selection timing tests](../PanlaneTests/Features/SubjectSelection/SelectionTimingTests.swift) check pauses between two ticks of the video's clock and frame boundaries at common frame rates.

## What is covered

| Area | Scenarios |
| --- | --- |
| Import | Metadata, orientation, temporary files, cancellation, retry and concurrent imports |
| Playback | State changes, live scrubbing, clip boundaries, interrupted seeks and errors |
| Tracking | Selection timing, confidence loss, recovery and partial results |
| Reframing | 9:16, 4:5 and 1:1 geometry, motion smoothing and video orientations |
| Export | MP4 dimensions, frame rate, duration and audio trimming |
| Saving | Photos permission, cancellation, retry, duplicate saves, full storage and interrupted work |

## Run the tests

Press `⌘U` in Xcode, or run the `PanlaneTests` target with coverage from the repository root.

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

Change the destination to match an installed simulator if necessary.

## Coverage reports

A [Python exporter](../scripts/export_coverage.py) turns the Xcode result bundle into Cobertura XML. It counts source lines of the app only, without test targets and non-executable lines. [Codecov](https://codecov.io/gh/AntonPavloviOS/Panlane) shows project and patch coverage in each pull request. These statuses are informational and don't block merges.

Xcode and Codecov can show different numbers because they aggregate coverage in different ways.
