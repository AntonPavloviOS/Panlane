import Foundation
import SwiftParser
import SwiftSyntax

enum Mode: String {
    case preview = "--preview"
    case lint = "--lint"
    case fix = "--fix"
}

func collectSwiftFiles(at paths: [String]) throws -> [URL] {
    let fileManager = FileManager.default
    var files: Set<URL> = []

    for path in paths {
        let url = URL(fileURLWithPath: path).standardizedFileURL
        var isDirectory: ObjCBool = false

        guard fileManager.fileExists(
            atPath: url.path,
            isDirectory: &isDirectory
        ) else {
            throw CocoaError(.fileNoSuchFile)
        }

        if isDirectory.boolValue {
            guard let enumerator = fileManager.enumerator(
                at: url,
                includingPropertiesForKeys: [.isRegularFileKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else {
                throw CocoaError(.fileReadUnknown)
            }

            for case let file as URL in enumerator {
                if file.lastPathComponent == "DerivedData" {
                    enumerator.skipDescendants()
                    continue
                }

                guard file.pathExtension == "swift",
                      try file.resourceValues(
                          forKeys: [.isRegularFileKey]
                      ).isRegularFile == true else {
                    continue
                }

                files.insert(file.standardizedFileURL)
            }
        } else if url.pathExtension == "swift" {
            files.insert(url)
        }
    }

    return files.sorted { $0.path < $1.path }
}

func organize(_ source: String) -> String {
    let syntax = Parser.parse(source: source)
    let organized = DeclarationOrganizer().rewrite(syntax)

    return PreviewOrganizer().rewrite(organized).description
}

func run() throws -> Int32 {
    let arguments = Array(CommandLine.arguments.dropFirst())

    guard let first = arguments.first,
          let mode = Mode(rawValue: first),
          arguments.count > 1 else {
        print("Usage: CodeStyle --preview|--lint|--fix <paths...>")
        return 2
    }

    let files = try collectSwiftFiles(
        at: Array(arguments.dropFirst())
    )

    guard !files.isEmpty else {
        print("No Swift files found.")
        return 2
    }

    if mode == .preview, files.count != 1 {
        print("Preview mode requires exactly one Swift file.")
        return 2
    }

    var changedFiles = 0

    for file in files {
        let source = try String(contentsOf: file, encoding: .utf8)
        let result = organize(source)

        if mode == .preview {
            print(result, terminator: "")
            return 0
        }

        guard source != result else {
            continue
        }

        changedFiles += 1

        let path = file.path.replacingOccurrences(
            of: FileManager.default.currentDirectoryPath + "/",
            with: ""
        )

        switch mode {
        case .lint:
            print("Requires organization: \(path)")

        case .fix:
            try result.write(
                to: file,
                atomically: true,
                encoding: .utf8
            )

            print("Organized: \(path)")

        case .preview:
            break
        }
    }

    print("")

    switch mode {
    case .lint:
        print("\(changedFiles)/\(files.count) files require organization.")
        return changedFiles == 0 ? 0 : 1

    case .fix:
        print("\(changedFiles)/\(files.count) files organized.")
        return 0

    case .preview:
        return 0
    }
}

do {
    exit(try run())
} catch {
    print("CodeStyle error: \(error.localizedDescription)")
    exit(2)
}
