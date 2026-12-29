import SwiftSyntax

final class PreviewOrganizer: SyntaxRewriter {

    // MARK: - Methods

    override func visit(
        _ node: SourceFileSyntax
    ) -> SourceFileSyntax {
        var statements = Array(node.statements)

        guard let index = statements.firstIndex(where: {
            isPreview($0)
        }) else {
            return node
        }

        var statement = statements[index]

        guard !statement.leadingTrivia.contains(where: {
            if case .lineComment(let comment) = $0 {
                return comment.contains("MARK:")
            }

            return false
        }) else {
            return node
        }

        let preservedTrivia = Array(statement.leadingTrivia)
            .drop(while: {
                switch $0 {
                case .newlines, .spaces, .tabs:
                    return true
                default:
                    return false
                }
            })

        statement.leadingTrivia = Trivia(
            pieces: [
                .newlines(2),
                .lineComment(MarkSection.previews.mark),
                .newlines(2)
            ] + Array(preservedTrivia)
        )

        statements[index] = statement

        return node.with(
            \.statements,
            CodeBlockItemListSyntax(statements)
        )
    }

    // MARK: - Private Methods

    private func isPreview(_ item: CodeBlockItemSyntax) -> Bool {
        if let macro = item.item.as(MacroExpansionExprSyntax.self) {
            return macro.macroName.text == "Preview"
        }

        if let macro = item.item.as(MacroExpansionDeclSyntax.self) {
            return macro.macroName.text == "Preview"
        }

        return false
    }
}
