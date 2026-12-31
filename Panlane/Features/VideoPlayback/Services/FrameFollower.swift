//
//  FrameFollower.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import CoreMedia

@MainActor
final class FrameFollower {

    // MARK: - Private Properties

    private let driver: any PlaybackDriving
    private var target: CMTime?
    private var task: Task<Void, Never>?

    // MARK: - Initialization

    init(driver: any PlaybackDriving) {
        self.driver = driver
    }

    // MARK: - Methods

    func follow(_ time: CMTime, onFrame: @escaping @MainActor (CMTime) -> Void) {
        target = time
        guard task == nil else { return }

        task = Task { [weak self, driver] in
            while !Task.isCancelled, let next = self?.takeTarget() {
                await driver.showFrame(near: next)
                guard !Task.isCancelled else { return }
                onFrame(driver.currentTime())
            }

            guard !Task.isCancelled else { return }
            self?.task = nil
        }
    }

    @discardableResult
    func stop() -> Bool {
        let wasFollowing = task != nil
        task?.cancel()
        task = nil
        target = nil
        return wasFollowing
    }

    // MARK: - Private Methods

    private func takeTarget() -> CMTime? {
        defer { target = nil }
        return target
    }
}
