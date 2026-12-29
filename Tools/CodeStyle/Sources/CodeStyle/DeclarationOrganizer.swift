import SwiftSyntax

final class DeclarationOrganizer: SyntaxRewriter {

    // MARK: - Private Properties

    private let classifier = DeclarationClassifier()
    private let sorter = DeclarationSorter()

    // MARK: - Methods

    override func visit(
        _ node: MemberBlockSyntax
    ) -> MemberBlockSyntax {
        let node = super.visit(node)
        let members = sorter.sort(Array(node.members))

        let sections = Set(
            members.compactMap {
                classifier.classify($0.decl)
            }
        )

        guard sections.count > 1 else {
            return node
        }

        var previousSection: MarkSection?
        var updatedMembers: [MemberBlockItemSyntax] = []

        for member in members {
            guard let section = classifier.classify(member.decl) else {
                updatedMembers.append(member)
                previousSection = nil
                continue
            }

            var updatedMember = member

            if section != previousSection,
               !containsMark(member.leadingTrivia),
               let indentation = indentation(
                   in: member.leadingTrivia
               ) {
                let originalTrivia = Array(member.leadingTrivia)
                let preservedTrivia = originalTrivia.drop(while: {
                    switch $0 {
                    case .newlines, .spaces, .tabs:
                        return true
                    default:
                        return false
                    }
                })

                let trivia = Trivia(
                    pieces: [
                        .newlines(2),
                        .spaces(indentation),
                        .lineComment(section.mark),
                        .newlines(2),
                        .spaces(indentation)
                    ] + Array(preservedTrivia)
                )

                updatedMember.leadingTrivia = trivia
            }

            updatedMembers.append(updatedMember)
            previousSection = section
        }

        return node.with(
            \.members,
            MemberBlockItemListSyntax(updatedMembers)
        )
    }

    // MARK: - Private Methods

    private func containsMark(_ trivia: Trivia) -> Bool {
        trivia.contains { piece in
            if case .lineComment(let comment) = piece {
                return comment.contains("MARK:")
            }

            return false
        }
    }

    private func indentation(in trivia: Trivia) -> Int? {
        let pieces = Array(trivia)

        guard pieces.contains(where: {
            if case .newlines = $0 {
                return true
            }

            return false
        }) else {
            return nil
        }

        for piece in pieces.reversed() {
            switch piece {
            case .spaces(let count):
                return count

            case .newlines:
                return 0

            default:
                continue
            }
        }

        return nil
    }
}
