<table align="center">
  <tr>
    <th><a href="README.md">Overview</a></th>
    <th><a href="docs/architecture.md">Architecture</a></th>
    <th><a href="docs/testing.md">Testing</a></th>
    <th><a href="docs/performance.md">Performance</a></th>
    <th><a href="docs/automation.md">Automation</a></th>
    <th>Contributing</th>
  </tr>
</table>

# Contributing

The source code is public for viewing and evaluation, so feedback is the best way to help. Please read the [LICENSE](LICENSE) before you reuse any part of the project.

## Share feedback

- [Report a bug](https://github.com/AntonPavloviOS/Panlane/issues/new?template=bug_report.yml)
- [Request a feature](https://github.com/AntonPavloviOS/Panlane/issues/new?template=feature_request.yml)
- [Report a performance issue](https://github.com/AntonPavloviOS/Panlane/issues/new?template=performance_issue.yml)

The forms ask for the steps, device and iOS version needed to reproduce a problem.

## How changes reach main

1. Tasks live on the [project board](https://github.com/users/AntonPavloviOS/projects/2) and move from Backlog to Ready, In Progress, In Review and Done.
2. Every change gets its own branch and a pull request. The [template](.github/pull_request_template.md) covers testing, accessibility, performance, concurrency and documentation.
3. The **Lint** and **Build & Test** checks must pass, the branch must be up to date and every conversation must be resolved.
4. Squash merging keeps the history linear. Force pushes and deletion of `main` are blocked.

## Code quality

[![Xcode](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fxcode.json)](https://developer.apple.com/xcode/) [![SwiftLint](https://img.shields.io/endpoint?url=https%3A%2F%2Fgist.githubusercontent.com%2FAntonPavloviOS%2F6ce07ec2a4bd5d30625eb68a4caa86ae%2Fraw%2Fswiftlint.json)](https://github.com/realm/SwiftLint) [![SwiftFormat](https://img.shields.io/badge/SwiftFormat-0.64.8-brightgreen)](https://github.com/nicklockwood/SwiftFormat)

| Tool | Responsibility |
| --- | --- |
| SwiftLint | Static analysis. Runs during every Xcode build. |
| SwiftFormat | Source code formatting |
| [CodeStyle](Tools/CodeStyle) | Order of declarations and MARK sections |

CodeStyle is a separate Swift package built with SwiftSyntax and isn't linked to the app. It sorts declarations, adds MARK sections, places previews at the end and never changes the order of stored properties. Running it twice gives the same result.

Run the checks from the repository root before you open a pull request:

```bash
swiftlint lint --strict

swiftformat Panlane PanlaneTests PanlaneUITests --lint

swift run --package-path Tools/CodeStyle CodeStyle \
  --lint Panlane PanlaneTests PanlaneUITests

swift test --package-path Tools/CodeStyle
```

The [Swift Code Style Guide](STYLE_GUIDE.md) lists the tool versions, formatting rules and declaration order.
