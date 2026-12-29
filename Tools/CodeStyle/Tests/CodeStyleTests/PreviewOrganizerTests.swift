import SwiftParser
import Testing

@testable import CodeStyle

struct PreviewOrganizerTests {

    // MARK: - Tests

    @Test
    func insertsPreviewMark() {
        let source = """
        struct Example {}

        #Preview("Default") {
            Example()
        }
        """

        let expected = """
        struct Example {}

        // MARK: - Previews

        #Preview("Default") {
            Example()
        }
        """

        #expect(organize(source) == expected)
    }

    @Test
    func preservesExistingMark() {
        let source = """
        struct Example {}

        // MARK: - Previews

        #Preview("Default") {
            Example()
        }
        """

        #expect(organize(source) == source)
    }

    @Test
    func preservesMultiplePreviews() {
        let source = """
        struct Example {}

        #Preview("Default") {
            Example()
        }

        #Preview("Accessibility") {
            Example()
        }
        """

        let result = organize(source)

        #expect(result.contains("#Preview(\"Default\")"))
        #expect(result.contains("#Preview(\"Accessibility\")"))
        #expect(result.components(separatedBy: "// MARK: - Previews").count == 2)
    }

    @Test
    func preservesConditionalCompilation() {
        let source = """
        struct Example {}

        #Preview {
            Example()
        }

        #if DEBUG
        private struct PreviewHelper {}

        #Preview("Debug") {
            Example()
        }
        #endif
        """

        let result = organize(source)

        #expect(result.contains("#if DEBUG"))
        #expect(result.contains("private struct PreviewHelper {}"))
        #expect(result.contains("#Preview(\"Debug\")"))
        #expect(result.contains("#endif"))
    }

    @Test
    func preservesFileWithoutPreviews() {
        let source = """
        struct Example {}
        """

        #expect(organize(source) == source)
    }

    @Test
    func isIdempotent() {
        let source = """
        struct Example {}

        #Preview {
            Example()
        }
        """

        let firstPass = organize(source)

        #expect(organize(firstPass) == firstPass)
    }

    // MARK: - Private Methods

    private func organize(_ source: String) -> String {
        let syntax = Parser.parse(source: source)
        return PreviewOrganizer().rewrite(syntax).description
    }
}
