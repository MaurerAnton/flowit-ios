// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

/// Port of `com.bytehamster.flowitgame.model.Field`.
/// Represents one board cell with immutable target border `color`,
/// dynamic fill `modifier`, and BFS scratch flag `isVisited`.
public struct Field: Equatable, Hashable, Codable, Sendable {
    public var color: FlowColor
    public var modifier: Modifier
    public var isVisited: Bool

    public init(color: FlowColor, modifier: Modifier, isVisited: Bool = false) {
        self.color = color
        self.modifier = modifier
        self.isVisited = isVisited
    }

    public init(colorChar: Character, modifierChar: Character) {
        self.color = FlowColor.from(fileChar: colorChar)
        self.modifier = Modifier.from(fileChar: modifierChar)
        self.isVisited = false
    }

    public func clone() -> Field {
        Field(color: color, modifier: modifier, isVisited: isVisited)
    }
}
