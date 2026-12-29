// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Combine
import Foundation
import SwiftUI

#if canImport(UIKit)
import UIKit
#endif

/// Active tile pulse/diff metadata for smooth SwiftUI animations.
public struct AnimatedFillCell: Equatable, Identifiable {
    public let id: String
    public let coord: GridCoord
    public let newModifier: Modifier
    public let delaySeconds: Double

    public init(coord: GridCoord, newModifier: Modifier, delaySeconds: Double) {
        self.id = "\(coord.col)-\(coord.row)-\(newModifier.rawValue)-\(Int(delaySeconds * 1000))"
        self.coord = coord
        self.newModifier = newModifier
        self.delaySeconds = delaySeconds
    }
}

/// Observable ViewModel for the Game state (`GameState.java`).
/// Supports:
/// - Move execution with exact upstream Filler plans
/// - Wave-by-wave animated fill playback (can be disabled for deterministic unit tests)
/// - Undo stack of previous board snapshots + step counter
/// - Restart / reset to initial board state
/// - Win detection, sound cues (`click`, `fill`, `won`), haptics, new-best detection
/// - Previous / Next level navigation within pack and lock enforcement
public final class GameViewModel: ObservableObject {
    @Published public private(set) var level: Level
    @Published public private(set) var stepsUsed: Int = 0
    @Published public private(set) var bestSteps: Int = ProgressStore.stepsNotSolved
    @Published public private(set) var isFilling: Bool = false
    @Published public private(set) var isWon: Bool = false
    @Published public private(set) var isLocked: Bool = false
    @Published public private(set) var isNewBest: Bool = false
    @Published public private(set) var activeWaves: [AnimatedFillCell] = []
    @Published public private(set) var lastTouchedCoord: GridCoord?
    @Published public private(set) var highlightedHintCoord: GridCoord?
    @Published public private(set) var wiggleTrigger: Int = 0
    @Published public private(set) var boardRevision: Int = 0

    private let store: ProgressStore
    private let catalog: LevelCatalog
    private let soundPlayer: SoundPlaying
    private let hapticEnabledProvider: () -> Bool
    private let supportsAnimation: Bool

    private var undoStack: [(snapshot: BoardSnapshot, steps: Int)] = []

    public init(
        level: Level,
        store: ProgressStore,
        catalog: LevelCatalog = .builtIn,
        soundPlayer: SoundPlaying? = nil,
        animated: Bool = true,
        hapticEnabledProvider: (() -> Bool)? = nil
    ) {
        self.level = level
        self.store = store
        self.catalog = catalog
        self.soundPlayer = soundPlayer ?? FlowitSoundPlayer()
        self.supportsAnimation = animated
        self.hapticEnabledProvider = hapticEnabledProvider ?? { store.isHapticsOn }
        loadLevel(level, playEntrySound: false)
    }

    public var width: Int { level.width }
    public var height: Int { level.height }
    public var canUndo: Bool { !undoStack.isEmpty && !isFilling && !isWon }
    public var undoDepth: Int { undoStack.count }

    public var bestStepsDisplay: String {
        if bestSteps == ProgressStore.stepsNotSolved {
            return "—"
        }
        return "\(bestSteps)"
    }

    public var optimalStepsDisplay: String {
        if level.optimalSteps <= 0 {
            return "—"
        }
        return "\(level.optimalSteps)"
    }

    public var isOptimalSolved: Bool {
        isWon && level.optimalSteps > 0 && stepsUsed <= level.optimalSteps
    }

    public var hasNextLevel: Bool {
        let pack = catalog.pack(for: level.packID)
        return level.indexInPack + 1 < pack.size
    }

    public var hasPreviousLevel: Bool {
        level.indexInPack > 0
    }

    public func loadLevel(_ newLevel: Level, playEntrySound: Bool = false) {
        if playEntrySound {
            triggerClickSound()
        }
        level = newLevel
        level.reset()
        stepsUsed = 0
        bestSteps = store.loadSteps(levelNumber: newLevel.number)
        isWon = false
        isFilling = false
        isNewBest = false
        isLocked = !store.isPlayable(newLevel, catalog: catalog)
        undoStack.removeAll()
        activeWaves.removeAll()
        lastTouchedCoord = nil
        highlightedHintCoord = nil
        boardRevision += 1
    }

    public func goToPreviousLevel() -> Bool {
        guard level.indexInPack > 0 else { return false }
        let pack = catalog.pack(for: level.packID)
        let prev = pack.level(at: level.indexInPack - 1)
        loadLevel(prev, playEntrySound: true)
        return true
    }

    public func goToNextLevel() -> Bool {
        let pack = catalog.pack(for: level.packID)
        let nextIndex = level.indexInPack + 1
        guard nextIndex < pack.size else { return false }
        let next = pack.level(at: nextIndex)
        loadLevel(next, playEntrySound: true)
        return true
    }

    public func tapCell(col: Int, row: Int) {
        guard !isFilling, !isWon, !isLocked else { return }

        switch FillerPlanner.planMove(on: level, col: col, row: row) {
        case .failure:
            return
        case .success(let plan):
            let preSnapshot = level.snapshot()
            undoStack.append((snapshot: preSnapshot, steps: stepsUsed))
            stepsUsed += 1
            lastTouchedCoord = GridCoord(col: col, row: row)
            highlightedHintCoord = nil

            triggerClickSound()
            triggerHapticImpact()

            if let rotated = plan.rotatedTo {
                level.map[col][row].modifier = rotated
            }

            if supportsAnimation && !plan.waves.isEmpty {
                playAnimatedWaves(plan: plan)
            } else {
                applyPlanImmediately(plan: plan)
            }
        }
    }

    private func applyPlanImmediately(plan: FillPlan) {
        for wave in plan.waves {
            if wave.playsFillSound && !wave.steps.isEmpty {
                triggerFillSound()
            }
            for step in wave.steps {
                level.map[step.coord.col][step.coord.row].modifier = step.newModifier
            }
        }
        finalizeMove(plan: plan)
    }

    private func playAnimatedWaves(plan: FillPlan) {
        isFilling = true
        let tasks = buildAnimatedCells(from: plan)
        activeWaves = tasks

        // Apply the plan immediately to the model so UI renders the filled cells with a pop animation.
        for wave in plan.waves {
            if wave.playsFillSound && !wave.steps.isEmpty {
                triggerFillSound()
            }
            for step in wave.steps {
                level.map[step.coord.col][step.coord.row].modifier = step.newModifier
            }
        }
        boardRevision += 1

        let maxDelay = tasks.map(\.delaySeconds).max() ?? 0.08
        let waitSeconds = min(0.35, max(0.12, maxDelay + 0.06))
        let nanoseconds = UInt64(waitSeconds * 1_000_000_000)

        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard let self else { return }
            self.activeWaves.removeAll()
            self.finalizeMove(plan: plan)
        }
    }

    private func buildAnimatedCells(from plan: FillPlan) -> [AnimatedFillCell] {
        var cells: [AnimatedFillCell] = []
        var elapsedMs = 0
        for wave in plan.waves {
            for step in wave.steps {
                cells.append(AnimatedFillCell(
                    coord: step.coord,
                    newModifier: step.newModifier,
                    delaySeconds: Double(elapsedMs) / 1000.0
                ))
            }
            elapsedMs += wave.delayMilliseconds
        }
        return cells
    }

    private func finalizeMove(plan: FillPlan) {
        isFilling = false
        boardRevision += 1

        let won = FlowitEngine.isWon(level: level)
        if won {
            isWon = true
            let previousBest = store.loadSteps(levelNumber: level.number)
            let wasPreviouslySolved = store.isSolved(levelNumber: level.number)
            store.makePlayed(levelNumber: level.number)
            store.saveSteps(levelNumber: level.number, steps: stepsUsed)
            bestSteps = store.loadSteps(levelNumber: level.number)
            isNewBest = wasPreviouslySolved && stepsUsed < previousBest && previousBest < ProgressStore.stepsNotSolved
            triggerWonSound()
            triggerHapticNotification()
        } else {
            isWon = false
            isNewBest = false
        }
    }

    /// Synchronously finishes any in-flight animation (useful for tests and fast UI actions).
    public func completePendingAnimationIfNeeded() {
        guard isFilling else { return }
        activeWaves.removeAll()
        finalizeMove(plan: FillPlan(
            origin: lastTouchedCoord ?? GridCoord(col: 0, row: 0),
            kind: .flood,
            originColor: .empty,
            rotatedFrom: nil,
            rotatedTo: nil,
            waves: []
        ))
    }

    public func restart() {
        isNewBest = false
        if isFilling {
            completePendingAnimationIfNeeded()
        }
        if stepsUsed != 0 {
            wiggleTrigger += 1
        }
        triggerClickSound()
        level.reset()
        stepsUsed = 0
        isWon = false
        undoStack.removeAll()
        activeWaves.removeAll()
        lastTouchedCoord = nil
        highlightedHintCoord = nil
        boardRevision += 1
    }

    public func undo() {
        guard canUndo, let previous = undoStack.popLast() else { return }
        triggerClickSound()
        level.restore(previous.snapshot)
        stepsUsed = previous.steps
        isWon = false
        isNewBest = false
        activeWaves.removeAll()
        lastTouchedCoord = nil
        highlightedHintCoord = nil
        boardRevision += 1
    }

    public func requestHint() {
        guard !isFilling, !isWon, !isLocked else { return }
        triggerClickSound()
        highlightedHintCoord = FlowitHintEngine.nextHint(for: level, catalog: catalog)
    }

    public func fieldAt(col: Int, row: Int) -> Field {
        _ = boardRevision
        return level.fieldAt(col, row)
    }

    public func dismissWinAndAdvance() {
        highlightedHintCoord = nil
        _ = goToNextLevel()
    }

    // MARK: - Audio & Haptics

    private func triggerClickSound() {
        soundPlayer.play(.click, enabled: store.isVolumeOn)
    }

    private func triggerFillSound() {
        soundPlayer.play(.fill, enabled: store.isVolumeOn)
    }

    private func triggerWonSound() {
        soundPlayer.play(.won, enabled: store.isVolumeOn)
    }

    private func triggerHapticImpact() {
        guard hapticEnabledProvider() else { return }
        #if canImport(UIKit) && !targetEnvironment(simulator)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        #endif
    }

    private func triggerHapticNotification() {
        guard hapticEnabledProvider() else { return }
        #if canImport(UIKit) && !targetEnvironment(simulator)
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        #endif
    }
}
