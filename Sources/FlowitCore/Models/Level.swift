// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

public enum PackID: Int, CaseIterable, Identifiable, Codable, Sendable, Hashable {
    case easy = 1
    case medium = 2
    case hard = 3
    case community = 4

    public var id: Int { rawValue }

    public var xmlFileName: String {
        switch self {
        case .easy: return "levelsEasy.xml"
        case .medium: return "levelsMedium.xml"
        case .hard: return "levelsHard.xml"
        case .community: return "levelsCommunity.xml"
        }
    }

    public var title: String {
        switch self {
        case .easy: return "EASY"
        case .medium: return "MEDIUM"
        case .hard: return "HARD"
        case .community: return "COMMUNITY"
        }
    }

    public var subtitle: String {
        switch self {
        case .easy: return "Friendly puzzles — no takeaway tricks needed"
        case .medium: return "Clever chains and mixed modifiers"
        case .hard: return "Deep multi-step brain teasers"
        case .community: return "Contributed levels from the Flowit community"
        }
    }
}

/// Port of `com.bytehamster.flowitgame.model.Level`.
public final class Level: Identifiable, Equatable {
    public let indexInPack: Int
    public let number: Int
    public let packID: PackID
    public let packTitle: String
    public let optimalSteps: Int
    public let solution: String
    public let author: String?
    public let width: Int
    public let height: Int

    public let originalMap: [[Field]]
    public var map: [[Field]]

    public var id: Int { number }

    public init(
        indexInPack: Int,
        number: Int,
        packID: PackID,
        packTitle: String? = nil,
        color: String,
        modifier: String,
        optimalSteps: Int,
        solution: String = "",
        author: String? = nil
    ) {
        self.indexInPack = indexInPack
        self.number = number
        self.packID = packID
        self.packTitle = packTitle ?? packID.title
        self.optimalSteps = optimalSteps
        self.solution = solution
        self.author = author

        let compactColor = color.filter { !$0.isWhitespace }
        let compactModifier = modifier.filter { !$0.isWhitespace }

        let w: Int
        let h: Int
        if compactColor.count == 6 * 8 && compactModifier.count == 6 * 8 {
            w = 6
            h = 8
        } else {
            w = 5
            h = 6
        }

        self.width = w
        self.height = h

        let colorChars = Array(compactColor)
        let modifierChars = Array(compactModifier)

        var built = [[Field]]()
        built.reserveCapacity(w)
        for col in 0..<w {
            var column = [Field]()
            column.reserveCapacity(h)
            for row in 0..<h {
                let idx = col + row * w
                if idx < colorChars.count && idx < modifierChars.count {
                    column.append(Field(colorChar: colorChars[idx], modifierChar: modifierChars[idx]))
                } else {
                    column.append(Field(color: .empty, modifier: .transparent))
                }
            }
            built.append(column)
        }

        self.originalMap = built
        self.map = built
        reset()
    }

    public func reset() {
        var fresh = [[Field]]()
        fresh.reserveCapacity(width)
        for col in 0..<width {
            var column = [Field]()
            column.reserveCapacity(height)
            for row in 0..<height {
                column.append(originalMap[col][row].clone())
            }
            fresh.append(column)
        }
        map = fresh
    }

    public func fieldAt(_ x: Int, _ y: Int) -> Field {
        map[x][y]
    }

    public func setField(_ field: Field, x: Int, y: Int) {
        map[x][y] = field
    }

    public func unvisitAll() {
        for col in 0..<width {
            for row in 0..<height {
                map[col][row].isVisited = false
            }
        }
    }

    public func snapshot() -> BoardSnapshot {
        BoardSnapshot(width: width, height: height, map: map)
    }

    public func restore(_ snapshot: BoardSnapshot) {
        guard snapshot.width == width, snapshot.height == height, snapshot.map.count == width else {
            return
        }
        map = snapshot.map.map { $0.map { $0.clone() } }
    }

    public static func == (lhs: Level, rhs: Level) -> Bool {
        lhs.number == rhs.number &&
        lhs.indexInPack == rhs.indexInPack &&
        lhs.packID == rhs.packID &&
        lhs.width == rhs.width &&
        lhs.height == rhs.height &&
        lhs.map == rhs.map
    }
}

/// Immutable board state captured for Undo support.
public struct BoardSnapshot: Equatable, Codable, Sendable {
    public let width: Int
    public let height: Int
    public let map: [[Field]]

    public init(width: Int, height: Int, map: [[Field]]) {
        self.width = width
        self.height = height
        self.map = map
    }
}

/// Port of `com.bytehamster.flowitgame.model.LevelPack`.
public final class LevelPack: Identifiable, Equatable {
    public let id: PackID
    public let levels: [Level]

    public init(id: PackID, levels: [Level]) {
        self.id = id
        self.levels = levels
    }

    public var size: Int {
        levels.count
    }

    public func level(at index: Int) -> Level {
        levels[index]
    }

    public static func == (lhs: LevelPack, rhs: LevelPack) -> Bool {
        lhs.id == rhs.id && lhs.levels.count == rhs.levels.count
    }
}
