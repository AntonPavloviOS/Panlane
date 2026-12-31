//
//  PlaybackAudioSession.swift
//  Panlane
//
//  Created by Anton on 12/31/26.
//

import AVFAudio

nonisolated protocol PlaybackAudioManaging: Sendable {
    @concurrent
    func prepare(for source: ImportedVideo.Source) async

    @concurrent
    func release() async
}

nonisolated struct PlaybackAudioSession: PlaybackAudioManaging {

    // MARK: - Methods

    @concurrent
    func prepare(for source: ImportedVideo.Source) async {
        let session = AVAudioSession.sharedInstance()

        switch source {
        case .photoLibrary:
            try? session.setCategory(.playback, mode: .moviePlayback)
        case .sample:
            try? session.setCategory(.ambient, mode: .default)
        }
    }

    @concurrent
    func release() async {
        let session = AVAudioSession.sharedInstance()

        guard session.category == .playback else { return }

        try? session.setActive(false, options: .notifyOthersOnDeactivation)
    }
}
