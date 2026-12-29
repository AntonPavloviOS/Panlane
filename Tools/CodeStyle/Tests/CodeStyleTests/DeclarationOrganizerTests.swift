import SwiftParser
import Testing

@testable import CodeStyle

struct DeclarationOrganizerTests {

    // MARK: - Tests

    @Test
    func insertsMarks() {
        let source = """
        struct Example {
            private let value: Int

            func execute() {}
        }
        """

        let expected = """
        struct Example {

            // MARK: - Private Properties

            private let value: Int

            // MARK: - Methods

            func execute() {}
        }
        """

        #expect(organize(source) == expected)
    }

    @Test
    func preservesExistingMarks() {
        let source = """
        struct Example {

            // MARK: - Properties

            let value: Int

            // MARK: - Navigation

            func navigate() {}
        }
        """

        #expect(organize(source) == source)
    }

    @Test
    func preservesSimpleEnum() {
        let source = """
        enum State {
            case idle
            case loading
            case ready
        }
        """

        #expect(organize(source) == source)
    }

    @Test
    func preservesSingleCategory() {
        let source = """
        struct Example {
            let value: Int
            let name: String
        }
        """

        #expect(organize(source) == source)
    }

    @Test
    func preservesDocumentation() {
        let source = """
        struct Example {
            let value: Int

            /// Executes the operation.
            func execute() {}
        }
        """

        let result = organize(source)

        #expect(result.contains("    /// Executes the operation.\n    func execute()"))
    }

    @Test
    func isIdempotent() {
        let source = """
        struct Example {
            private let value: Int

            func execute() {}

            private func reset() {}
        }
        """

        let firstPass = organize(source)
        let secondPass = organize(firstPass)

        #expect(firstPass == secondPass)
    }

    // MARK: - Private Methods

    private func organize(_ source: String) -> String {
        let syntax = Parser.parse(source: source)
        return DeclarationOrganizer().rewrite(syntax).description
    }
}
