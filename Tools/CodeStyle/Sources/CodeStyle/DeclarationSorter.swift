import SwiftSyntax

struct DeclarationSorter {

    // MARK: - Private Properties

    private let classifier = DeclarationClassifier()

    // MARK: - Methods

    func sort(
        _ members: [MemberBlockItemSyntax]
    ) -> [MemberBlockItemSyntax] {
        guard members.allSatisfy({
            classifier.classify($0.decl) != nil
        }) else {
            return members
        }

        var result: [MemberBlockItemSyntax] = []
        var segment: [MemberBlockItemSyntax] = []

        for member in members {
            if containsMark(member.leadingTrivia) {
                result.append(contentsOf: sortSegment(segment))
                segment.removeAll()

                result.append(contentsOf: members.dropFirst(result.count))
                return result
            }

            segment.append(member)
        }

        result.append(contentsOf: sortSegment(segment))
        return result
    }

    private func sortSegment(
        _ members: [MemberBlockItemSyntax]
    ) -> [MemberBlockItemSyntax] {
        let sorted = members.enumerated().sorted { lhs, rhs in
            let lhsRank = rank(lhs.element)
            let rhsRank = rank(rhs.element)

            if lhsRank == rhsRank {
                return lhs.offset < rhs.offset
            }

            return lhsRank < rhsRank
        }
        .map(\.element)

        guard storedProperties(in: members)
            == storedProperties(in: sorted) else {
            return members
        }

        return sorted
    }

    // MARK: - Private Methods

    private func rank(_ member: MemberBlockItemSyntax) -> Int {
        guard let section = classifier.classify(member.decl) else {
            return Int.max
        }

        return MarkSection.allCases.firstIndex(of: section) ?? Int.max
    }

    private func storedProperties(
        in members: [MemberBlockItemSyntax]
    ) -> [String] {
        members.compactMap { member in
            guard let section = classifier.classify(member.decl),
                  section == .properties
                    || section == .privateProperties else {
                return nil
            }

            return member.decl.trimmedDescription
        }
    }

    private func containsMark(_ trivia: Trivia) -> Bool {
        trivia.contains { piece in
            if case .lineComment(let comment) = piece {
                return comment.contains("MARK:")
            }

            return false
        }
    }
}
