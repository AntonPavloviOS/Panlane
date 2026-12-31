<table align="center">
  <tr>
    <th><a href="../README.md">Overview</a></th>
    <th><a href="architecture.md">Architecture</a></th>
    <th><a href="testing.md">Testing</a></th>
    <th><a href="performance.md">Performance</a></th>
    <th>Automation</th>
    <th><a href="../CONTRIBUTING.md">Contributing</a></th>
  </tr>
</table>

# Automation

GitHub Actions checks every pull request to `main` and every push to `main`. You can also start the workflow by hand.

## Continuous integration

Both jobs of the [CI workflow](../.github/workflows/ci.yml) run in parallel, and both must pass before a merge.

| Job | What it checks |
| --- | --- |
| Lint | SwiftLint in strict mode, SwiftFormat, CodeStyle unit tests and declaration order |
| Build & Test | Application build, unit tests, coverage and test metrics |

**Lint** installs the pinned versions of SwiftLint and SwiftFormat and confirms them before it runs. It never changes source files.

**Build & Test** runs the unit tests on a simulator without code signing, then:

1. Creates the Xcode coverage report.
2. Exports line coverage to Cobertura XML and uploads it to Codecov with OIDC authentication.
3. Generates test metrics from the Xcode result bundle and publishes them from `main`.
4. Stores the results as workflow artifacts for 14 days.

| Artifact | Contents |
| --- | --- |
| `test-results` | Xcode test result bundle (`.xcresult`) |
| `code-coverage` | Coverage report (`coverage.txt`) |

Open the [Actions](https://github.com/AntonPavloviOS/Panlane/actions) tab to see the runs and download the artifacts.

## Badges

The version badges and test metrics come from the project itself, so nobody has to update them by hand.

| Badge | Source |
| --- | --- |
| Swift, iOS | Application build settings |
| Xcode | CI workflow |
| SwiftLint | Swift Package Manager lockfile |
| Unit tests, suites, executions | Xcode test result bundle |
| Xcode coverage | Application coverage report |

The [badge workflow](../.github/workflows/badges.yml) reads the versions, checks that they agree with each other and publishes them to a GitHub Gist as JSON for Shields.io. The [test metrics script](../scripts/update_test_metrics.py) does the same with the results of the CI run and never starts extra tests.

- Pull requests check both generators without publishing anything.
- Only changed values are published, and the protected `main` branch gets no automated commits.
- If publishing fails, CI continues. If the metrics can't be generated, CI fails.

The scripts use Python's standard library and the GitHub CLI. Their tests are in [scripts/tests](../scripts/tests).
