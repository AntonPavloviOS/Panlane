import SwiftParser
import SwiftSyntax
import Testing

@testable import CodeStyle

struct DeclarationSorterTests {

    // MARK: - Tests

    @Test
    func sortsDeclarationsByCategory() throws {
        let source = """
        struct Example {
            private func reset() {}
            private let value: Int
            static let count = 0
            func execute() {}
        }
        """

        let result = try sort(source)

        #expect(result == [
            "static let count = 0",
            "private let value: Int",
            "func execute() {}",
            "private func reset() {}"
        ])
    }

    @Test
    func preservesStoredPropertyOrder() throws {
        let source = """
        struct Example {
            private let first: Int
            let second: Int
        }
        """

        #expect(try sort(source) == [
            "private let first: Int",
            "let second: Int"
        ])
    }

    @Test
    func preservesOrderWithinCategory() throws {
        let source = """
        struct Example {
            func second() {}
            func first() {}
        }
        """

        #expect(try sort(source) == [
            "func second() {}",
            "func first() {}"
        ])
    }

    @Test
    func preservesCustomMarks() throws {
        let source = """
        struct Example {
            // MARK: - Navigation

            func navigate() {}

            let value: Int
        }
        """

        #expect(try sort(source) == [
            "func navigate() {}",
            "let value: Int"
        ])
    }

    // MARK: - Private Methods

    private func sort(_ source: String) throws -> [String] {
        let syntax = Parser.parse(source: source)

        let declaration = try #require(
            syntax.statements.first?.item.as(StructDeclSyntax.self)
        )

        return DeclarationSorter()
            .sort(Array(declaration.memberBlock.members))
            .map { $0.decl.trimmedDescription }
    }
}
