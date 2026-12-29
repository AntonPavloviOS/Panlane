# Swift Code Style

Panlane uses a consistent Swift code style enforced by
SwiftLint, SwiftFormat, and a custom SwiftSyntax-based tool.

## Toolchain

| Tool | Version | Responsibility |
| --- | --- | --- |
| SwiftLint | 0.65.1 | Static analysis and linting |
| SwiftFormat | 0.64.8 | Source code formatting |
| CodeStyle | Internal | Declaration organization |
| SwiftSyntax | 604.0.0 | Syntax parsing and rewriting |

## Formatting

- Use four spaces for indentation.
- Prefer a maximum line width of 120 characters.
- Use LF line endings.
- Remove trailing whitespace.
- Keep imports sorted.
- Separate testable imports from regular imports.
- Use trailing commas in multiline collection literals.
- Avoid unnecessary blank lines within methods.

## Declaration Organization

Use the following section order where applicable:

1. Nested Types
2. Cases
3. Static Properties
4. Properties
5. Private Properties
6. Computed Properties
7. Initialization
8. Lifecycle
9. Body
10. Private Views
11. Methods
12. Tests
13. Private Methods
14. Previews

Separate MARK sections with blank lines.

Existing domain-specific MARK sections are preserved.
Stored property order takes precedence over section ordering
to avoid changing initialization semantics.

## SwiftUI Previews

- Keep meaningful previews for visual development.
- Place previews after production declarations.
- Group previews under a dedicated Previews section.
- Preserve conditional compilation and preview support code.

## CodeStyle

CodeStyle is a standalone Swift package located in
`Tools/CodeStyle`. It is not linked to the application.

### Run tests

    swift test --package-path Tools/CodeStyle

### Preview changes

    swift run --package-path Tools/CodeStyle CodeStyle \
      --preview path/to/File.swift

### Check declaration organization

    swift run --package-path Tools/CodeStyle CodeStyle \
      --lint Panlane PanlaneTests PanlaneUITests

### Apply declaration organization

    swift run --package-path Tools/CodeStyle CodeStyle \
      --fix Panlane PanlaneTests PanlaneUITests

### Check formatting

    swiftformat Panlane PanlaneTests PanlaneUITests --lint

### Run static analysis

    swiftlint lint --strict

## Safety

CodeStyle uses conservative syntax-based transformations.

- Existing MARK sections are preserved.
- Stored property order is protected.
- Unclassified declarations restrict automatic sorting.
- Repeated execution should produce identical output.

Automated transformations do not guarantee semantic equivalence.
Review changes and run application tests before committing.

## Continuous Integration

The iOS CI workflow validates:

- SwiftLint
- SwiftFormat
- CodeStyle unit tests
- CodeStyle declaration organization
- Application build and unit tests
- Code coverage

All changes must satisfy the configured quality checks
before merging into main.
