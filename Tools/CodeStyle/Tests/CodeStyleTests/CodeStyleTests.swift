import SwiftParser
import SwiftSyntax
import Testing

@testable import CodeStyle

struct CodeStyleTests {

    // MARK: - Private Properties

    private let classifier = DeclarationClassifier()

    // MARK: - Tests

    @Test(arguments: [
        ("struct State {}", MarkSection.nestedTypes),
        ("enum State {}", .nestedTypes),
        ("typealias ID = String", .nestedTypes),
        ("case idle", .cases),
        ("case ready(Int)", .cases),
        ("static let value = 0", .staticProperties),
        ("private static let value = 0", .staticProperties),
        ("let value: Int", .properties),
        ("private let value: Int", .privateProperties),
        ("fileprivate var value = 0", .privateProperties),
        ("private(set) var value = 0", .properties),
        ("@State private var value = false", .privateProperties),
        ("var value: Int { 0 }", .computedProperties),
        ("private var value: Int { 0 }", .computedProperties),
        ("var value = 0 { didSet {} }", .properties),
        ("init() {}", .initialization),
        ("deinit {}", .initialization),
        ("var body: some View { EmptyView() }", .body),
        ("private var content: some View { EmptyView() }", .privateViews),
        ("func execute() {}", .methods),
        ("@Test func validatesInput() {}", .tests),
        ("@Test private func validatesInput() {}", .tests),
        ("@Test(arguments: [1, 2]) func validates(_ value: Int) {}", .tests),
        ("private func execute() {}", .privateMethods),
        ("fileprivate func execute() {}", .privateMethods),
        ("@concurrent func execute() async {}", .methods)
    ])
    func classifiesDeclaration(
        source: String,
        expected: MarkSection
    ) throws {
        let syntax = Parser.parse(
            source: "struct Example {\n\(source)\n}"
        )

        let declaration = try #require(
            syntax.statements.first?.item.as(StructDeclSyntax.self)
        )

        let member = try #require(
            declaration.memberBlock.members.first
        )

        #expect(classifier.classify(member.decl) == expected)
    }
}
