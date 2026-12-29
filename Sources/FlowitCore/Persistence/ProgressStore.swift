// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Combine
import Foundation

/// Persisted level completion & best-step state, mirroring upstream `playedState` SharedPreferences.
public struct PlayedProgress: Codable, Equatable, Sendable {
    public var solvedNumbers: Set<Int>
    public var bestSteps: [Int: Int]
    public var scrollOffsets: [Int: Double]

    public init(
        solvedNumbers: Set<Int> = [],
        bestSteps: [Int: Int] = [:],
        scrollOffsets: [Int: Double] = [:]
    ) {
        self.solvedNumbers = solvedNumbers
        self.bestSteps = bestSteps
        self.scrollOffsets = scrollOffsets
    }
}

/// Persisted app preferences, mirroring upstream `preferences` SharedPreferences + haptics.
public struct AppPreferences: Codable, Equatable, Sendable {
    public var volumeOn: Bool
    public var hapticsOn: Bool
    public var colorSchemeIndex: Int
    public var hasSeenTutorial: Bool

    public init(
        volumeOn: Bool = true,
        hapticsOn: Bool = true,
        colorSchemeIndex: Int = 0,
        hasSeenTutorial: Bool = false
    ) {
        self.volumeOn = volumeOn
        self.hapticsOn = hapticsOn
        self.colorSchemeIndex = colorSchemeIndex
        self.hasSeenTutorial = hasSeenTutorial
    }
}

/// Stores progress and preferences in JSON on disk (or in-memory for unit tests),
/// preserving every upstream rule:
/// - `STEPS_NOT_SOLVED = 999`
/// - `UNLOCK_NEXT_LEVELS = 5`
public final class ProgressStore: ObservableObject {
    public static let stepsNotSolved: Int = 999
    public static let unlockNextLevels: Int = 5
    public static let numberOfColorSchemes: Int = 2

    @Published public private(set) var progress: PlayedProgress
    @Published public private(set) var preferences: AppPreferences

    private let storageURL: URL?

    public init(storageURL: URL? = nil, initialProgress: PlayedProgress = PlayedProgress(), initialPreferences: AppPreferences = AppPreferences()) {
        self.storageURL = storageURL
        if let url = storageURL,
           FileManager.default.fileExists(atPath: url.path),
           let data = try? Data(contentsOf: url) {
            let decoder = JSONDecoder()
            if let savedProgress = try? decoder.decode(SavedEnvelope.self, from: data) {
                self.progress = savedProgress.progress
                self.preferences = savedProgress.preferences
                return
            }
        }
        self.progress = initialProgress
        self.preferences = initialPreferences
    }

    public static func defaultStore() -> ProgressStore {
        let baseDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let fileURL = baseDir.appendingPathComponent("flowit_progress.json")
        return ProgressStore(storageURL: fileURL)
    }

    private struct SavedEnvelope: Codable {
        let progress: PlayedProgress
        let preferences: AppPreferences
    }

    private func persist() {
        guard let url = storageURL else { return }
        let envelope = SavedEnvelope(progress: progress, preferences: preferences)
        do {
            let data = try JSONEncoder().encode(envelope)
            try data.write(to: url, options: .atomic)
        } catch {
            // Disk write failure must never crash gameplay.
        }
    }

    // MARK: - Progress

    public func makePlayed(levelNumber: Int) {
        progress.solvedNumbers.insert(levelNumber)
        persist()
    }

    public func makeUnPlayed(levelNumber: Int) {
        progress.solvedNumbers.remove(levelNumber)
        persist()
    }

    public func isSolved(levelNumber: Int) -> Bool {
        progress.solvedNumbers.contains(levelNumber)
    }

    public func loadSteps(levelNumber: Int) -> Int {
        progress.bestSteps[levelNumber] ?? Self.stepsNotSolved
    }

    /// Updates best step count only if strictly better than previous best (exact match to `State.saveSteps`).
    public func saveSteps(levelNumber: Int, steps: Int) {
        let current = loadSteps(levelNumber: levelNumber)
        if current > steps {
            progress.bestSteps[levelNumber] = steps
            persist()
        }
    }

    /// Exact port of `State.isPlayable(Level)`.
    public func isPlayable(_ level: Level, catalog: LevelCatalog) -> Bool {
        var cursor: Level? = level
        for _ in 0...Self.unlockNextLevels {
            guard let current = cursor else { return false }
            if current.indexInPack == 0 {
                if current.packID == .easy {
                    return true
                }
                guard let firstEasy = catalog.easy.levels.first,
                      let firstMedium = catalog.medium.levels.first else {
                    return false
                }
                switch current.packID {
                case .easy:
                    return true
                case .medium:
                    return isSolved(levelNumber: firstEasy.number)
                case .hard, .community:
                    return isSolved(levelNumber: firstMedium.number)
                }
            } else if isSolved(levelNumber: current.number) {
                return true
            }
            let pack = catalog.pack(for: current.packID)
            let prevIndex = current.indexInPack - 1
            if prevIndex >= 0 && prevIndex < pack.size {
                cursor = pack.level(at: prevIndex)
            } else {
                cursor = nil
            }
        }
        return false
    }

    /// Port of `LevelList` perfect-solution star check:
    /// `level.getOptimalSteps() != 0 && loadSteps(level.number) <= level.getOptimalSteps()`.
    public func isPerfect(_ level: Level) -> Bool {
        guard isSolved(levelNumber: level.number) else { return false }
        guard level.optimalSteps > 0 else { return false }
        return loadSteps(levelNumber: level.number) <= level.optimalSteps
    }

    public func solvedCount(in pack: LevelPack) -> Int {
        pack.levels.filter { isSolved(levelNumber: $0.number) }.count
    }

    public func perfectCount(in pack: LevelPack) -> Int {
        pack.levels.filter { isPerfect($0) }.count
    }

    public func totalSolvedCount(in catalog: LevelCatalog) -> Int {
        catalog.allLevels.filter { isSolved(levelNumber: $0.number) }.count
    }

    // MARK: - Scroll state

    public func scrollOffset(for packID: PackID) -> Double? {
        progress.scrollOffsets[packID.rawValue]
    }

    public func saveScrollOffset(_ offset: Double, for packID: PackID) {
        progress.scrollOffsets[packID.rawValue] = offset
        persist()
    }

    // MARK: - Preferences

    public var isVolumeOn: Bool {
        get { preferences.volumeOn }
        set {
            preferences.volumeOn = newValue
            persist()
        }
    }

    public var isHapticsOn: Bool {
        get { preferences.hapticsOn }
        set {
            preferences.hapticsOn = newValue
            persist()
        }
    }

    public var colorSchemeIndex: Int {
        get {
            if preferences.colorSchemeIndex >= 0 && preferences.colorSchemeIndex < Self.numberOfColorSchemes {
                return preferences.colorSchemeIndex
            }
            return 0
        }
        set {
            if newValue >= 0 && newValue < Self.numberOfColorSchemes {
                preferences.colorSchemeIndex = newValue
            } else {
                preferences.colorSchemeIndex = 0
            }
            persist()
        }
    }

    public func cycleColorScheme() {
        colorSchemeIndex = (colorSchemeIndex + 1) % Self.numberOfColorSchemes
    }

    public var hasSeenTutorial: Bool {
        get { preferences.hasSeenTutorial }
        set {
            preferences.hasSeenTutorial = newValue
            persist()
        }
    }

    public func resetAllProgress() {
        progress = PlayedProgress()
        persist()
    }

    public func resetAll() {
        progress = PlayedProgress()
        preferences = AppPreferences()
        persist()
    }
}
