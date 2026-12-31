//
//  VideoExportError.swift
//  Panlane
//

nonisolated enum VideoExportError: Error, Equatable {
    case invalidTimeline
    case unsupportedExport
}
