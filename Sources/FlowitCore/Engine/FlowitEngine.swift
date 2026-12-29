// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

public enum MoveResult: Equatable {
    case ignored
    case executed(plan: FillPlan, won: Bool)
}

public struct SolutionStep: Equatable, Sendable {
    public let notation: String
    public let coord: GridCoord

    public init(notation: String, coord: GridCoord) {
        self.notation = notation
        self.coord = coord
    }
}

public struct SolutionReplayResult: Equatable, Sendable {
    public let totalSteps: Int
    public let executedSteps: Int
    public let solved: Bool
    public let invalidStep: SolutionStep?

    public init(totalSteps: Int, executedSteps: Int, solved: Bool, invalidStep: SolutionStep?) {
        self.totalSteps = totalSteps
        self.executedSteps = executedSteps
        self.solved = solved
        self.invalidStep = invalidStep
    }
}

/// Core deterministic game engine applying Flowit rules (exact port of `GameState.triggerField` + `checkWon`).
public enum FlowitEngine {

    /// Applies a tile tap to `level` in-place following exact upstream ordering:
    /// 1. Determine `Filler` from pre-rotation modifier.
    /// 2. If rotating modifier, rotate cell modifier on board.
    /// 3. Apply filler waves.
    /// 4. Evaluate win condition.
    @discardableResult
    public static func applyMove(on level: Level, col: Int, row: Int) -> MoveResult {
        switch FillerPlanner.planMove(on: level, col: col, row: row) {
        case .failure:
            return .ignored
        case .success(let plan):
            if let rotated = plan.rotatedTo {
                level.map[col][row].modifier = rotated
            }
            for wave in plan.waves {
                for step in wave.steps {
                    level.map[step.coord.col][step.coord.row].modifier = step.newModifier
                }
            }
            let won = isWon(level: level)
            return .executed(plan: plan, won: won)
        }
    }

    /// Port of `GameState.checkWon()`.
    public static func isWon(level: Level) -> Bool {
        for row in 0..<level.height {
            for col in 0..<level.width {
                let field = level.fieldAt(col, row)
                if let expectedColor = field.modifier.colorEquivalent, field.color != expectedColor {
                    return false
                }
            }
        }
        return true
    }

    /// Parses upstream solution notation like `"B4,E2,A5,C3"` (column A-E/F, 1-indexed row from top).
    public static func parseSolution(_ solution: String) -> [SolutionStep] {
        let trimmed = solution.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        var steps: [SolutionStep] = []
        for rawToken in trimmed.split(separator: ",") {
            let token = rawToken.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
            guard token.count >= 2, let first = token.first else { continue }
            let colVal = Int(first.asciiValue ?? 0) - Int(Character("A").asciiValue ?? 65)
            let rowStr = String(token.dropFirst())
            guard let rowNumber = Int(rowStr), rowNumber >= 1 else { continue }
            steps.append(SolutionStep(
                notation: token,
                coord: GridCoord(col: colVal, row: rowNumber - 1)
            ))
        }
        return steps
    }

    /// Replays a solution string on `level`, resetting it first.
    public static func playSolution(on level: Level, solutionString: String) -> SolutionReplayResult {
        level.reset()
        let steps = parseSolution(solutionString)
        var executed = 0
        for step in steps {
            let res = applyMove(on: level, col: step.coord.col, row: step.coord.row)
            if case .ignored = res {
                return SolutionReplayResult(
                    totalSteps: steps.count,
                    executedSteps: executed,
                    solved: false,
                    invalidStep: step
                )
            }
            executed += 1
        }
        return SolutionReplayResult(
            totalSteps: steps.count,
            executedSteps: executed,
            solved: isWon(level: level),
            invalidStep: nil
        )
    }

    /// All cells on the current board that can accept a tap.
    public static func interactiveCoords(in level: Level) -> [GridCoord] {
        var coords: [GridCoord] = []
        for col in 0..<level.width {
            for row in 0..<level.height {
                if level.fieldAt(col, row).modifier.isInteractive {
                    coords.append(GridCoord(col: col, row: row))
                }
            }
        }
        return coords
    }

    /// Count of non-empty board cells that do not yet match their target border color.
    public static func mismatchedCellCount(in level: Level) -> Int {
        var count = 0
        for row in 0..<level.height {
            for col in 0..<level.width {
                let f = level.fieldAt(col, row)
                if let expected = f.modifier.colorEquivalent, f.color != expected {
                    count += 1
                }
            }
        }
        return count
    }
}
