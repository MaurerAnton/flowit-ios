// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import AVFoundation
import Foundation

public enum FlowitSound: String, CaseIterable, Sendable {
    case click = "click"
    case fill = "fill"
    case won = "won"
}

public protocol SoundPlaying: AnyObject {
    func preload()
    func play(_ sound: FlowitSound, enabled: Bool)
}

/// Pure-Swift AVAudioPlayer wrapper playing the three upstream PCM WAV assets:
/// `click.wav`, `fill.wav`, and `won.wav`.
public final class FlowitSoundPlayer: NSObject, SoundPlaying, AVAudioPlayerDelegate {
    private var players: [FlowitSound: AVAudioPlayer] = [:]
    private var audioSessionConfigured = false

    public override init() {
        super.init()
        configureSessionIfNeeded()
        preload()
    }

    private func configureSessionIfNeeded() {
        guard !audioSessionConfigured else { return }
        audioSessionConfigured = true
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
        try? session.setActive(true)
    }

    public func preload() {
        for sound in FlowitSound.allCases {
            guard players[sound] == nil else { continue }
            if let url = resourceURL(for: sound) {
                do {
                    let player = try AVAudioPlayer(contentsOf: url)
                    player.delegate = self
                    player.prepareToPlay()
                    players[sound] = player
                } catch {
                    // Simulator without audio output must not crash.
                }
            }
        }
    }

    public func play(_ sound: FlowitSound, enabled: Bool) {
        guard enabled else { return }
        if players[sound] == nil {
            preload()
        }
        guard let player = players[sound] else { return }
        player.currentTime = 0
        player.play()
    }

    private func resourceURL(for sound: FlowitSound) -> URL? {
        let bundleCandidates: [Bundle] = [
            .main,
            Bundle(for: FlowitSoundPlayer.self)
        ]
        for bundle in bundleCandidates {
            if let url = bundle.url(forResource: sound.rawValue, withExtension: "wav", subdirectory: "Sounds") {
                return url
            }
            if let url = bundle.url(forResource: sound.rawValue, withExtension: "wav") {
                return url
            }
        }
        if let resURL = Bundle.main.resourceURL {
            let direct = resURL.appendingPathComponent("Sounds/\(sound.rawValue).wav")
            if FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
        }
        return nil
    }
}

/// Deterministic silent recorder for unit tests and UI test fast mode.
public final class RecordingSoundPlayer: SoundPlaying {
    public private(set) var playedEvents: [FlowitSound] = []
    public private(set) var preloadCount: Int = 0

    public init() {}

    public func preload() {
        preloadCount += 1
    }

    public func play(_ sound: FlowitSound, enabled: Bool) {
        guard enabled else { return }
        playedEvents.append(sound)
    }

    public func reset() {
        playedEvents.removeAll()
    }
}
