<table align="center">
  <tr>
    <th><a href="../README.md">Overview</a></th>
    <th><a href="architecture.md">Architecture</a></th>
    <th><a href="testing.md">Testing</a></th>
    <th>Performance</th>
    <th><a href="automation.md">Automation</a></th>
    <th><a href="../CONTRIBUTING.md">Contributing</a></th>
  </tr>
</table>

# Performance

Panlane scales 4K UHD frames to 1080p before Vision analyzes them, which reduces the number of input pixels by 75%. Appearance sampling and export still use the original video.

| Metric | 4K frames | Scaled to 1080p | Change |
| --- | ---: | ---: | ---: |
| Median tracking time | 9.54 s | 6.17 s | **−35.3%** |
| Median export time | 4.42 s | 4.41 s | −0.2% |
| Peak app memory (Debug) | 196.6 MB | 95.1 MB | **−51.6%** |

Both builds used the same 4K HEVC clip (3840 × 2160, 59.97 fps, about 13 seconds) and a 9:16 export at 1080 × 1920 on an iPhone 17 Pro with iOS 27.3.1 and Xcode 27.2.

Instruments recorded the times with **Profile (Release)**. Each median covers three edits after one warm-up, and export time excludes saving to Photos. Xcode recorded peak memory in a separate **Run (Debug)** session of three consecutive edits per build.

## Profiling Panlane on iPhone

Measure how long a user waits for tracking and export, and how much memory the app uses across edits. Keep the same signposts in both revisions. Record the commit IDs, device, iOS and Xcode versions, build configurations and output settings.

### Reference edit

1. Use **Choose Video** with the same locally stored landscape file in Photos. A short 3840 × 2160 HEVC clip near 60 fps works well. Record its duration and frame rate. The built-in demo reads saved tracking coordinates and skips the tracking workload.
2. Start at the same frame. Select the same visible subject with a similar box. Keep a private reference screenshot of the selection. Confirm that tracking reaches the same point in both builds.
3. Keep **9:16**, play the first five seconds of the preview, pause, and export at **1080p** (1080 × 1920). Confirm that saving succeeds, then return to the home screen for ten seconds. Use the original input on every pass.
4. Keep the power connection and Low Power Mode setting fixed. Let the phone cool between sessions. Resolve Photos permissions and local downloads before measurement. Repeat interrupted runs and note the reason for excluding them.

### Time the pipeline

On the physical device, choose **Product → Profile** with the scheme's **Profile** action set to **Release**. In Instruments choose **Blank**, add **os_signposts**, and record Panlane. Find the **PanlanePipeline** category. Run one warm-up edit and three measured edits in the same process. Stop recording before inspecting the intervals.

| Interval | What it measures |
| --- | --- |
| ImportVideo | File transfer and validation after the selection in Photos |
| TrackSubject | Frame reading, tracking, any recovery work and timeline construction |
| PreparePreview | Video boundary resolution when needed and crop path preparation |
| ExportVideo | Session setup, rendering or passthrough, and output size verification |
| SaveToPhotos | The Photos write transaction, measured separately from export |

Read the elapsed **Duration** for each successful interval. Use the first preview preparation after tracking. Exclude the warm-up, cancellations and errors. An interval closes on any exit. Keep the three raw observations and report their median per stage. These intervals exclude user interaction and do not sum to an end-to-end latency.

### Measure memory in a separate session

Launch from Xcode with **Run**. Use the same Run configuration and debugger settings on both revisions and disclose them separately from Profile. In the **Debug navigator → Memory** report, read current memory after ten seconds on the home screen. Perform three reference edits in that process with no relaunch. Record current memory after each ten-second wait and the highest value observed during the entire session. Report the session peak and the final reading separately from the timing medians.

If memory continues to rise, profile a separate **Allocations** run. Use **Mark Generation** before and after each cycle. Inspect remaining allocations and the VM Tracker timeline. Check suspicious objects with **Leaks** or the memory graph. A higher post-edit footprint alone does not establish a leak.

### Investigate and verify

- **CPU Profiler** or **Time Profiler** with **os_signposts**. Select the TrackSubject or ExportVideo interval and inspect Panlane's call tree. CPU samples help identify expensive paths. Use signpost durations for elapsed time.
- **Animation Hitches**. In a separate edit, play and scrub the video, then cycle 9:16 → 4:5 → 1:1 → 9:16. Confirm that the crop follows the subject and that no additional TrackSubject interval appears when switching ratios.
- **Additional workloads**. Keep 1080p and 4K sources at 30 and 60 fps, longer clips, tracking loss, 720p and 4K exports, and cancellation tests separate from the reference edit. Check output size, duration, frame rate, audio sync and tracking quality. Record thermal or GPU observations separately when available.

### Evidence for review

Save traces outside the repository. Capture a memory report after cycle three and a signpost timeline with the duration table after stopping the timing recording. Use the same time scale and filters for the matching screenshots after optimization. Add a call tree or allocation comparison when it explains the change. Crop out personal information. Publish the paired screenshots in the pull request and link the measured summary from the README. Report regressions and unchanged metrics alongside improvements.

[Recording performance data](https://developer.apple.com/documentation/os/recording-performance-data) · [Gathering information about memory use](https://developer.apple.com/documentation/xcode/gathering-information-about-memory-use) · [CPU profiling](https://developer.apple.com/videos/play/wwdc2025/308/)
