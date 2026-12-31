//
//  AppLinkTests.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import Foundation
import Testing

@testable import Panlane

@Suite("App links", .enabled(if: Repository.readme != nil, "A physical device can't read the repository"))
struct AppLinkTests {

    // MARK: - Tests

    @Test("Every link opens a page published from docs", arguments: AppLink.allCases)
    func publishedPage(link: AppLink) {
        let page = Repository.root.appending(path: "docs/\(link.rawValue)/index.html")
        #expect(FileManager.default.fileExists(atPath: page.path(percentEncoded: false)))
    }

    @Test("The README shows the same addresses as the app", arguments: AppLink.allCases)
    func readme(link: AppLink) throws {
        let readme = try #require(Repository.readme)
        let isListed = readme.contains("(\(link.url.absoluteString))")
        #expect(isListed, "The README has no link to \(link.url.absoluteString)")
    }
}

private enum Repository {

    // MARK: - Static Properties

    static let root = URL(filePath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .deletingLastPathComponent()

    static let readme = try? String(contentsOf: root.appending(path: "README.md"), encoding: .utf8)
}
