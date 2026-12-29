import SwiftParser
import SwiftSyntax
import Testing

@testable import CodeStyle

struct XCTestClassificationTests {

    // MARK: - Tests

    @Test(arguments: [
        ("override func setUpWithError() throws {}", MarkSection.lifecycle),
        ("override func tearDownWithError() throws {}", .lifecycle),
        ("override func setUp() {}", .lifecycle),
        ("override func tearDown() {}", .lifecycle),
        ("func testExample() throws {}", .tests),
        ("func testLaunchPerformance() {}", .tests),
        ("private func testHelper() {}", .privateMethods),
        ("func testHelper(_ value: Int) {}", .methods),
        ("private func launchApp() {}", .privateMethods)
    ])
    func classifiesXCTestMethods(
        source: String,
        expected: MarkSection
    ) throws {
        let syntax = Parser.parse(source: """
        final class ExampleTests: XCTestCase {
            \(source)
        }
        """)

        let declaration = try #require(
            syntax.statements.first?.item.as(ClassDeclSyntax.self)
        )

        let member = try #require(
            declaration.memberBlock.members.first
        )

        #expect(
            DeclarationClassifier().classify(member.decl) == expected
        )
    }

    @Test
    func preservesRegularMethods() throws {
        let syntax = Parser.parse(source: """
        final class Example {
            func testConnection() {}
        }
        """)

        let declaration = try #require(
            syntax.statements.first?.item.as(ClassDeclSyntax.self)
        )

        let member = try #require(
            declaration.memberBlock.members.first
        )

        #expect(
            DeclarationClassifier().classify(member.decl) == .methods
        )
    }
}
