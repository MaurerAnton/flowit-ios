// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

/// Summary statistics for a level pack, surfaced on LevelPackSelectView and AboutView.
public struct PackStats: Equatable, Sendable {
    public let packID: PackID
    public let totalLevels: Int
    public let solvedLevels: Int
    public let perfectLevels: Int
    public let fiveBySixCount: Int
    public let sixByEightCount: Int

    public var completionFraction: Double {
        guard totalLevels > 0 else { return 0 }
        return Double(solvedLevels) / Double(totalLevels)
    }
}

/// Validated level structure report used by unit tests and developer diagnostics.
public struct LevelValidationIssue: Equatable, Sendable {
    public let packID: PackID
    public let levelNumber: Int
    public let message: String
}

/// Deterministic hint finder:
/// 1. If the level ships an upstream `solution` string and current board matches a replayable prefix,
///    returns the next move from that optimal solution.
/// 2. Otherwise performs a bounded greedy/beam search over interactive tiles to find a move that
///    reduces mismatched cells or eventually solves the board.
public enum FlowitHintEngine {

    /// Computes a recommended next tap coordinate for the given level state, or `nil` if already won.
    public static func nextHint(for level: Level, catalog: LevelCatalog? = nil, maxDepth: Int = 5) -> GridCoord? {
        if FlowitEngine.isWon(level: level) {
            return nil
        }

        // Fast path: replay deterministic upstream solution on a fresh copy to find first divergent step.
        if !level.solution.isEmpty {
            if let coord = nextStepFromKnownSolution(level: level) {
                return coord
            }
        }

        // Fallback: bounded BFS/DFS search from current state.
        if let coord = searchHint(level: level, maxDepth: maxDepth) {
            return coord
        }

        // Last resort: pick first interactive tile.
        return FlowitEngine.interactiveCoords(in: level).first
    }

    private static func nextStepFromKnownSolution(level: Level) -> GridCoord? {
        let steps = FlowitEngine.parseSolution(level.solution)
        guard !steps.isEmpty else { return nil }

        let clone = cloneFromOriginal(level)

        for (idx, step) in steps.enumerated() {
            // Check if current live board matches clone board before this step.
            if boardsEqual(clone, level) {
                return step.coord
            }
            let res = FlowitEngine.applyMove(on: clone, col: step.coord.col, row: step.coord.row)
            if case .ignored = res {
                return nil
            }
            if idx == steps.count - 1 {
                // Board didn't match any pre-step state
                return nil
            }
        }
        return nil
    }

    private static func cloneFromOriginal(_ level: Level) -> Level {
        var colorRows = [Character]()
        var modRows = [Character]()
        for row in 0..<level.height {
            for col in 0..<level.width {
                let f = level.originalMap[col][row]
                colorRows.append(encodeColor(f.color))
                modRows.append(encodeModifier(f.modifier))
            }
        }
        return Level(
            indexInPack: level.indexInPack,
            number: level.number,
            packID: level.packID,
            color: String(colorRows),
            modifier: String(modRows),
            optimalSteps: level.optimalSteps,
            solution: level.solution,
            author: level.author
        )
    }

    private static func cloneLevel(_ level: Level) -> Level {
        var colorRows = [Character]()
        var modRows = [Character]()
        for row in 0..<level.height {
            for col in 0..<level.width {
                let f = level.fieldAt(col, row)
                colorRows.append(encodeColor(f.color))
                modRows.append(encodeModifier(f.modifier))
            }
        }
        return Level(
            indexInPack: level.indexInPack,
            number: level.number,
            packID: level.packID,
            color: String(colorRows),
            modifier: String(modRows),
            optimalSteps: level.optimalSteps,
            solution: level.solution,
            author: level.author
        )
    }

    private static func encodeColor(_ c: FlowColor) -> Character {
        switch c {
        case .dark: return "d"
        case .green: return "g"
        case .blue: return "b"
        case .orange: return "o"
        case .red: return "r"
        case .empty: return "0"
        }
    }

    private static func encodeModifier(_ m: Modifier) -> Character {
        switch m {
        case .dark: return "d"
        case .green: return "g"
        case .blue: return "b"
        case .orange: return "o"
        case .red: return "r"
        case .empty: return "0"
        case .transparent: return "X"
        case .flood: return "F"
        case .bomb: return "B"
        case .up: return "U"
        case .right: return "R"
        case .left: return "L"
        case .down: return "D"
        case .rotateUp: return "w"
        case .rotateRight: return "x"
        case .rotateLeft: return "a"
        case .rotateDown: return "s"
        }
    }

    private static func boardsEqual(_ a: Level, _ b: Level) -> Bool {
        guard a.width == b.width, a.height == b.height else { return false }
        for col in 0..<a.width {
            for row in 0..<a.height {
                let fa = a.fieldAt(col, row)
                let fb = b.fieldAt(col, row)
                if fa.color != fb.color || fa.modifier != fb.modifier {
                    return false
                }
            }
        }
        return true
    }

    private static func searchHint(level: Level, maxDepth: Int) -> GridCoord? {
        let interactive = FlowitEngine.interactiveCoords(in: level)
        guard !interactive.isEmpty else { return nil }

        struct Node {
            let snapshot: BoardSnapshot
            let firstMove: GridCoord
            let mismatches: Int
            let depth: Int
        }

        var frontier: [Node] = []
        var seenBoards = Set<String>()
        seenBoards.insert(boardSignature(level))

        for coord in interactive {
            let clone = cloneLevel(level)
            clone.restore(level.snapshot())
            let res = FlowitEngine.applyMove(on: clone, col: coord.col, row: coord.row)
            if case .executed = res {
                if FlowitEngine.isWon(level: clone) {
                    return coord
                }
                let mismatch = FlowitEngine.mismatchedCellCount(in: clone)
                let sig = boardSignature(clone)
                if seenBoards.insert(sig).inserted {
                    frontier.append(Node(snapshot: clone.snapshot(), firstMove: coord, mismatches: mismatch, depth: 1))
                }
            }
        }

        var bestNode = frontier.min { $0.mismatches < $1.mismatches }
        var currentDepth = 0

        while currentDepth < maxDepth && !frontier.isEmpty {
            frontier.sort { $0.mismatches < $1.mismatches }
            let slice = Array(frontier.prefix(12))
            var nextFrontier: [Node] = []

            for node in slice {
                let clone = cloneLevel(level)
                clone.restore(node.snapshot)
                for coord in interactive {
                    let probe = cloneLevel(level)
                    probe.restore(node.snapshot)
                    let res = FlowitEngine.applyMove(on: probe, col: coord.col, row: coord.row)
                    if case .executed = res {
                        if FlowitEngine.isWon(level: probe) {
                            return node.firstMove
                        }
                        let mismatch = FlowitEngine.mismatchedCellCount(in: probe)
                        let sig = boardSignature(probe)
                        if seenBoards.insert(sig).inserted {
                            let child = Node(
                                snapshot: probe.snapshot(),
                                firstMove: node.firstMove,
                                mismatches: mismatch,
                                depth: node.depth + 1
                            )
                            if let currentBest = bestNode {
                                if mismatch < currentBest.mismatches {
                                    bestNode = child
                                }
                            } else {
                                bestNode = child
                            }
                            nextFrontier.append(child)
                        }
                    }
                }
            }
            frontier = nextFrontier
            currentDepth += 1
        }

        return bestNode?.firstMove
    }

    private static func boardSignature(_ level: Level) -> String {
        var chars = [Character]()
        chars.reserveCapacity(level.width * level.height * 2)
        for row in 0..<level.height {
            for col in 0..<level.width {
                let f = level.fieldAt(col, row)
                chars.append(encodeColor(f.color))
                chars.append(encodeModifier(f.modifier))
            }
        }
        return String(chars)
    }
}

/// Validates all loaded level packs for structural integrity.
public enum LevelValidator {
    public static func validate(catalog: LevelCatalog) -> [LevelValidationIssue] {
        var issues: [LevelValidationIssue] = []
        var seenNumbers = Set<Int>()

        for pack in catalog.allPacks {
            if pack.levels.isEmpty {
                issues.append(LevelValidationIssue(packID: pack.id, levelNumber: -1, message: "Pack is empty"))
            }
            for (idx, level) in pack.levels.enumerated() {
                if level.indexInPack != idx {
                    issues.append(LevelValidationIssue(
                        packID: pack.id,
                        levelNumber: level.number,
                        message: "indexInPack mismatch: expected \(idx), got \(level.indexInPack)"
                    ))
                }
                if !seenNumbers.insert(level.number).inserted {
                    issues.append(LevelValidationIssue(
                        packID: pack.id,
                        levelNumber: level.number,
                        message: "Duplicate level number \(level.number)"
                    ))
                }
                if (level.width == 5 && level.height == 6) || (level.width == 6 && level.height == 8) {
                    // Valid supported dimensions
                } else {
                    issues.append(LevelValidationIssue(
                        packID: pack.id,
                        levelNumber: level.number,
                        message: "Unexpected dimensions \(level.width)x\(level.height)"
                    ))
                }
                if level.originalMap.count != level.width {
                    issues.append(LevelValidationIssue(
                        packID: pack.id,
                        levelNumber: level.number,
                        message: "Map column count mismatch"
                    ))
                }
                for col in 0..<level.width {
                    if level.originalMap[col].count != level.height {
                        issues.append(LevelValidationIssue(
                            packID: pack.id,
                            levelNumber: level.number,
                            message: "Map row count mismatch at col \(col)"
                        ))
                    }
                }
                if level.optimalSteps < 0 {
                    issues.append(LevelValidationIssue(
                        packID: pack.id,
                        levelNumber: level.number,
                        message: "Negative optimalSteps"
                    ))
                }
            }
        }
        return issues
    }
}
