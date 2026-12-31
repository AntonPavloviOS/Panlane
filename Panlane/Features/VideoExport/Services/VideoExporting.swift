//
//  VideoExporting.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

typealias ExportProgress = @MainActor @Sendable (Double) -> Void

nonisolated protocol VideoExporting: Sendable {
    @concurrent
    func export(
        video: ImportedVideo,
        preview: ReframingPreview,
        quality: VideoExportQuality,
        progress: @escaping ExportProgress
    ) async throws -> ExportedVideo
}
