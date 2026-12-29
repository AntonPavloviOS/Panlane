enum MarkSection: String, CaseIterable {
    case nestedTypes = "Nested Types"
    case cases = "Cases"
    case staticProperties = "Static Properties"
    case properties = "Properties"
    case privateProperties = "Private Properties"
    case computedProperties = "Computed Properties"
    case initialization = "Initialization"
    case lifecycle = "Lifecycle"
    case body = "Body"
    case privateViews = "Private Views"
    case methods = "Methods"
    case tests = "Tests"
    case privateMethods = "Private Methods"
    case previews = "Previews"

    var mark: String {
        "// MARK: - \(rawValue)"
    }
}
