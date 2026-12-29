import SwiftSyntax

struct DeclarationClassifier {

    // MARK: - Methods

    func classify(_ declaration: DeclSyntax) -> MarkSection? {
        if declaration.is(EnumCaseDeclSyntax.self) {
            return .cases
        }

        if declaration.is(StructDeclSyntax.self)
            || declaration.is(ClassDeclSyntax.self)
            || declaration.is(EnumDeclSyntax.self)
            || declaration.is(ActorDeclSyntax.self)
            || declaration.is(TypeAliasDeclSyntax.self)
            || declaration.is(ProtocolDeclSyntax.self) {
            return .nestedTypes
        }

        if declaration.is(InitializerDeclSyntax.self)
            || declaration.is(DeinitializerDeclSyntax.self) {
            return .initialization
        }

        if let variable = declaration.as(VariableDeclSyntax.self) {
            return classifyVariable(variable)
        }

        if let function = declaration.as(FunctionDeclSyntax.self) {
            let isTest = function.attributes.contains { element in
                guard let attribute = element.as(AttributeSyntax.self) else {
                    return false
                }

                return attribute.attributeName.trimmedDescription == "Test"
            }

            if isXCTestCase(function) {
                let name = function.name.text

                if ["setUp", "setUpWithError", "tearDown", "tearDownWithError"]
                    .contains(name) {
                    return .lifecycle
                }

                if name.hasPrefix("test"),
                   function.signature.parameterClause.parameters.isEmpty,
                   !isPrivate(function.modifiers) {
                    return .tests
                }
            }

            if isTest {
                return .tests
            }

            return isPrivate(function.modifiers)
                ? .privateMethods
                : .methods
        }

        return nil
    }

    // MARK: - Private Methods

    private func isXCTestCase(_ function: FunctionDeclSyntax) -> Bool {
        var ancestor = function.parent

        while let node = ancestor {
            if let declaration = node.as(ClassDeclSyntax.self) {
                return declaration.inheritanceClause?.inheritedTypes.contains {
                    let name = $0.type.trimmedDescription
                    return name == "XCTestCase" || name == "XCTest.XCTestCase"
                } ?? false
            }

            if node.is(StructDeclSyntax.self)
                || node.is(EnumDeclSyntax.self)
                || node.is(ActorDeclSyntax.self)
                || node.is(ExtensionDeclSyntax.self) {
                return false
            }

            ancestor = node.parent
        }

        return false
    }

    private func classifyVariable(
        _ variable: VariableDeclSyntax
    ) -> MarkSection {
        let modifiers = variable.modifiers
        let privateAccess = isPrivate(modifiers)

        if modifiers.contains(where: {
            $0.name.text == "static" || $0.name.text == "class"
        }) {
            return .staticProperties
        }

        if variable.bindings.count == 1,
           let binding = variable.bindings.first,
           let pattern = binding.pattern.as(IdentifierPatternSyntax.self) {
            let name = pattern.identifier.text
            let type = binding.typeAnnotation?.type.trimmedDescription

            if name == "body", type == "some View" {
                return .body
            }

            if privateAccess,
               type == "some View",
               isComputed(binding) {
                return .privateViews
            }
        }

        if variable.bindings.allSatisfy({ isComputed($0) }) {
            return .computedProperties
        }

        return privateAccess ? .privateProperties : .properties
    }

    private func isComputed(_ binding: PatternBindingSyntax) -> Bool {
        guard let accessorBlock = binding.accessorBlock else {
            return false
        }

        switch accessorBlock.accessors {
        case .getter:
            return true

        case .accessors(let accessors):
            return accessors.contains {
                ["get", "set", "_read", "_modify"]
                    .contains($0.accessorSpecifier.text)
            }

        @unknown default:
            return false
        }
    }

    private func isPrivate(_ modifiers: DeclModifierListSyntax) -> Bool {
        modifiers.contains {
            $0.detail == nil &&
            ($0.name.text == "private" || $0.name.text == "fileprivate")
        }
    }
}
