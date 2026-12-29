// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

public struct GridCoord: Hashable, Codable, Sendable {
    public let col: Int
    public let row: Int

    public init(col: Int, row: Int) {
        self.col = col
        self.row = row
    }
}

public enum FillKind: Equatable, Codable, Sendable {
    case flood
    case bomb
    case direction(dx: Int, dy: Int)

    /// Upstream delay per layer/cell in milliseconds.
    public var stepDelayMilliseconds: Int {
        switch self {
        case .flood:
            return FillKind.floodDelayMilliseconds
        case .bomb:
            return FillKind.bombDelayMilliseconds
        case .direction:
            return FillKind.directionDelayMilliseconds
        }
    }

    public static let floodDelayMilliseconds = 60
    public static let bombDelayMilliseconds = 100
    public static let directionDelayMilliseconds = 40
}

public struct FillStep: Equatable, Codable, Sendable {
    public let coord: GridCoord
    public let newModifier: Modifier

    public init(coord: GridCoord, newModifier: Modifier) {
        self.coord = coord
        self.newModifier = newModifier
    }
}

/// A wave of cells filled simultaneously (or sequentially for directional / bomb fills).
public struct FillWave: Equatable, Codable, Sendable {
    public let delayMilliseconds: Int
    public let steps: [FillStep]
    public let playsFillSound: Bool

    public init(delayMilliseconds: Int, steps: [FillStep], playsFillSound: Bool) {
        self.delayMilliseconds = delayMilliseconds
        self.steps = steps
        self.playsFillSound = playsFillSound
    }
}

public struct FillPlan: Equatable, Codable, Sendable {
    public let origin: GridCoord
    public let kind: FillKind
    public let originColor: FlowColor
    public let rotatedFrom: Modifier?
    public let rotatedTo: Modifier?
    public let waves: [FillWave]

    public init(
        origin: GridCoord,
        kind: FillKind,
        originColor: FlowColor,
        rotatedFrom: Modifier?,
        rotatedTo: Modifier?,
        waves: [FillWave]
    ) {
        self.origin = origin
        self.kind = kind
        self.originColor = originColor
        self.rotatedFrom = rotatedFrom
        self.rotatedTo = rotatedTo
        self.waves = waves
    }

    public var allTouchedCoords: Set<GridCoord> {
        var set = Set<GridCoord>()
        for wave in waves {
            for step in wave.steps {
                set.insert(step.coord)
            }
        }
        return set
    }

    /// Total simulated animation duration in milliseconds (at 1.0x speed).
    public var totalDurationMilliseconds: Int {
        waves.reduce(0) { $0 + $1.delayMilliseconds }
    }
}

public enum FillPlanError: Error, Equatable {
    case outOfBounds
    case nonInteractiveCell(Modifier)
}

/// Pure, deterministic port of `Filler.java`, `FloodFiller.java`,
/// `DirectionFiller.java`, and `BombFiller.java`.
public enum FillerPlanner {

    /// Determines the `FillKind` for a cell before rotation, matching `Filler.get(...)`.
    public static func fillKind(for modifier: Modifier) -> FillKind? {
        switch modifier {
        case .flood:
            return .flood
        case .bomb:
            return .bomb
        case .up, .rotateUp:
            return .direction(dx: 0, dy: -1)
        case .right, .rotateRight:
            return .direction(dx: 1, dy: 0)
        case .left, .rotateLeft:
            return .direction(dx: -1, dy: 0)
        case .down, .rotateDown:
            return .direction(dx: 0, dy: 1)
        default:
            return nil
        }
    }

    /// Computes a `FillPlan` on a copy of the level map without mutating `level`.
    public static func planMove(on level: Level, col: Int, row: Int) -> Result<FillPlan, FillPlanError> {
        guard col >= 0, col < level.width, row >= 0, row < level.height else {
            return .failure(.outOfBounds)
        }
        let originField = level.fieldAt(col, row)
        guard let kind = fillKind(for: originField.modifier) else {
            return .failure(.nonInteractiveCell(originField.modifier))
        }

        var working = level.map.map { $0.map { $0.clone() } }
        let originModifier = originField.modifier
        let originColor = originField.color
        let rotatedFrom: Modifier?
        let rotatedTo: Modifier?
        if originModifier.isRotating {
            rotatedFrom = originModifier
            let next = originModifier.rotate()
            rotatedTo = next
            working[col][row].modifier = next
        } else {
            rotatedFrom = nil
            rotatedTo = nil
        }

        let targetModifier = Modifier.from(color: originColor)
        let waves: [FillWave]

        switch kind {
        case .flood:
            waves = planFlood(
                working: &working,
                width: level.width,
                height: level.height,
                originCol: col,
                originRow: row,
                targetModifier: targetModifier
            )
        case .bomb:
            waves = planBomb(
                working: &working,
                width: level.width,
                height: level.height,
                originCol: col,
                originRow: row,
                targetModifier: targetModifier
            )
        case .direction(let dx, let dy):
            waves = planDirection(
                working: &working,
                width: level.width,
                height: level.height,
                originCol: col,
                originRow: row,
                dx: dx,
                dy: dy,
                targetModifier: targetModifier
            )
        }

        return .success(FillPlan(
            origin: GridCoord(col: col, row: row),
            kind: kind,
            originColor: originColor,
            rotatedFrom: rotatedFrom,
            rotatedTo: rotatedTo,
            waves: waves
        ))
    }

    /// Exact port of `FloodFiller.floodBFS(...)`: BFS from origin; tries filling `EMPTY` cells
    /// with targetModifier first, and if none filled, tries taking back `targetModifier` cells to `EMPTY`.
    private static func planFlood(
        working: inout [[Field]],
        width: Int,
        height: Int,
        originCol: Int,
        originRow: Int,
        targetModifier: Modifier
    ) -> [FillWave] {
        // Pass 1: EMPTY -> targetModifier
        var pass1Waves: [FillWave] = []
        var somethingFilled = false
        var visited = Array(repeating: Array(repeating: false, count: height), count: width)
        var queue: [(col: Int, row: Int, distance: Int)] = [(originCol, originRow, 0)]
        var head = 0
        visited[originCol][originRow] = true
        var lastDistance = 1

        while head < queue.count {
            let node = queue[head]
            head += 1
            let neighbors: [(Int, Int, Int)] = [
                (node.col - 1, node.row, node.distance + 1),
                (node.col + 1, node.row, node.distance + 1),
                (node.col, node.row - 1, node.distance + 1),
                (node.col, node.row + 1, node.distance + 1)
            ]
            for (nc, nr, dist) in neighbors {
                guard nc >= 0, nc < width, nr >= 0, nr < height else { continue }
                if visited[nc][nr] { continue }
                visited[nc][nr] = true
                if working[nc][nr].modifier == .empty {
                    if lastDistance != dist {
                        lastDistance = dist
                        pass1Waves.append(FillWave(
                            delayMilliseconds: FillKind.flood.stepDelayMilliseconds,
                            steps: [],
                            playsFillSound: true
                        ))
                    }
                    working[nc][nr].modifier = targetModifier
                    let step = FillStep(coord: GridCoord(col: nc, row: nr), newModifier: targetModifier)
                    if pass1Waves.isEmpty {
                        pass1Waves.append(FillWave(
                            delayMilliseconds: FillKind.flood.stepDelayMilliseconds,
                            steps: [step],
                            playsFillSound: true
                        ))
                    } else {
                        let existing = pass1Waves.removeLast()
                        pass1Waves.append(FillWave(
                            delayMilliseconds: existing.delayMilliseconds,
                            steps: existing.steps + [step],
                            playsFillSound: existing.playsFillSound
                        ))
                    }
                    somethingFilled = true
                    queue.append((nc, nr, dist))
                }
            }
        }

        if somethingFilled {
            return pass1Waves
        }

        // Pass 2: targetModifier -> EMPTY
        var pass2Waves: [FillWave] = []
        visited = Array(repeating: Array(repeating: false, count: height), count: width)
        queue = [(originCol, originRow, 0)]
        head = 0
        visited[originCol][originRow] = true
        lastDistance = 1

        while head < queue.count {
            let node = queue[head]
            head += 1
            let neighbors: [(Int, Int, Int)] = [
                (node.col - 1, node.row, node.distance + 1),
                (node.col + 1, node.row, node.distance + 1),
                (node.col, node.row - 1, node.distance + 1),
                (node.col, node.row + 1, node.distance + 1)
            ]
            for (nc, nr, dist) in neighbors {
                guard nc >= 0, nc < width, nr >= 0, nr < height else { continue }
                if visited[nc][nr] { continue }
                visited[nc][nr] = true
                if working[nc][nr].modifier == targetModifier {
                    if lastDistance != dist {
                        lastDistance = dist
                        pass2Waves.append(FillWave(
                            delayMilliseconds: FillKind.flood.stepDelayMilliseconds,
                            steps: [],
                            playsFillSound: true
                        ))
                    }
                    working[nc][nr].modifier = .empty
                    let step = FillStep(coord: GridCoord(col: nc, row: nr), newModifier: .empty)
                    if pass2Waves.isEmpty {
                        pass2Waves.append(FillWave(
                            delayMilliseconds: FillKind.flood.stepDelayMilliseconds,
                            steps: [step],
                            playsFillSound: true
                        ))
                    } else {
                        let existing = pass2Waves.removeLast()
                        pass2Waves.append(FillWave(
                            delayMilliseconds: existing.delayMilliseconds,
                            steps: existing.steps + [step],
                            playsFillSound: existing.playsFillSound
                        ))
                    }
                    queue.append((nc, nr, dist))
                }
            }
        }
        return pass2Waves
    }

    /// Exact port of `DirectionFiller.doFill(...)`: walks in direction `(dx, dy)` filling contiguous
    /// `EMPTY` cells with `targetModifier`; if none, takes back `targetModifier` cells to `EMPTY`.
    private static func planDirection(
        working: inout [[Field]],
        width: Int,
        height: Int,
        originCol: Int,
        originRow: Int,
        dx: Int,
        dy: Int,
        targetModifier: Modifier
    ) -> [FillWave] {
        let delay = FillKind.directionDelayMilliseconds

        func runPass(from: Modifier, to: Modifier) -> (waves: [FillWave], filled: Bool) {
            var x = originCol + dx
            var y = originRow + dy
            var result: [FillWave] = []
            var filledAny = false
            while x >= 0 && x < width && y >= 0 && y < height && working[x][y].modifier == from {
                working[x][y].modifier = to
                filledAny = true
                result.append(FillWave(
                    delayMilliseconds: delay,
                    steps: [FillStep(coord: GridCoord(col: x, row: y), newModifier: to)],
                    playsFillSound: true
                ))
                x += dx
                y += dy
            }
            return (result, filledAny)
        }

        let forward = runPass(from: .empty, to: targetModifier)
        if forward.filled {
            return forward.waves
        }
        let backward = runPass(from: targetModifier, to: .empty)
        return backward.waves
    }

    /// Exact port of `BombFiller.fill()`: fills center, then 4 orthogonal neighbors, then 4 diagonals.
    /// Cells with `TRANSPARENT` modifier are never overwritten.
    private static func planBomb(
        working: inout [[Field]],
        width: Int,
        height: Int,
        originCol: Int,
        originRow: Int,
        targetModifier: Modifier
    ) -> [FillWave] {
        let delay = FillKind.bomb.stepDelayMilliseconds

        func makeStep(col: Int, row: Int) -> FillStep? {
            guard col >= 0, col < width, row >= 0, row < height else { return nil }
            if working[col][row].modifier != .transparent {
                working[col][row].modifier = targetModifier
                return FillStep(coord: GridCoord(col: col, row: row), newModifier: targetModifier)
            }
            return nil
        }

        var waves: [FillWave] = []

        if let center = makeStep(col: originCol, row: originRow) {
            waves.append(FillWave(delayMilliseconds: delay, steps: [center], playsFillSound: true))
        } else {
            waves.append(FillWave(delayMilliseconds: delay, steps: [], playsFillSound: true))
        }

        let orthogonalCoords = [
            (originCol + 1, originRow),
            (originCol, originRow + 1),
            (originCol - 1, originRow),
            (originCol, originRow - 1)
        ]
        let orthoSteps = orthogonalCoords.compactMap { makeStep(col: $0.0, row: $0.1) }
        waves.append(FillWave(delayMilliseconds: delay, steps: orthoSteps, playsFillSound: orthoSteps.isEmpty == false))

        let diagonalCoords = [
            (originCol + 1, originRow - 1),
            (originCol + 1, originRow + 1),
            (originCol - 1, originRow - 1),
            (originCol - 1, originRow + 1)
        ]
        let diagSteps = diagonalCoords.compactMap { makeStep(col: $0.0, row: $0.1) }
        waves.append(FillWave(delayMilliseconds: delay, steps: diagSteps, playsFillSound: diagSteps.isEmpty == false))

        return waves
    }
}
