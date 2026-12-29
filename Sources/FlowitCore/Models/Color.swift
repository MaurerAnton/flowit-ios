// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import Foundation

public enum FlowColor: String, CaseIterable, Codable, Sendable, Hashable {
    case dark
    case green
    case blue
    case orange
    case red
    case empty

    public static func from(fileChar: Character) -> FlowColor {
        switch fileChar {
        case "r":
            return .red
        case "g":
            return .green
        case "b":
            return .blue
        case "o":
            return .orange
        case "d":
            return .dark
        default:
            return .empty
        }
    }
}

public enum Modifier: String, CaseIterable, Codable, Sendable, Hashable {
    case dark
    case green
    case blue
    case orange
    case red
    case empty
    case transparent
    case flood
    case bomb
    case up
    case right
    case left
    case down
    case rotateUp
    case rotateRight
    case rotateLeft
    case rotateDown

    public static func from(fileChar: Character) -> Modifier {
        switch fileChar {
        case "r":
            return .red
        case "g":
            return .green
        case "b":
            return .blue
        case "o":
            return .orange
        case "d":
            return .dark
        case "F":
            return .flood
        case "U":
            return .up
        case "R":
            return .right
        case "L":
            return .left
        case "D":
            return .down
        case "w":
            return .rotateUp
        case "x":
            return .rotateRight
        case "a":
            return .rotateLeft
        case "s":
            return .rotateDown
        case "B":
            return .bomb
        case "0":
            return .empty
        default:
            return .transparent
        }
    }

    public static func from(color: FlowColor) -> Modifier {
        switch color {
        case .dark:
            return .dark
        case .green:
            return .green
        case .blue:
            return .blue
        case .orange:
            return .orange
        case .red:
            return .red
        case .empty:
            return .empty
        }
    }

    /// Port of `Converter.convertColor(Modifier)`.
    public var colorEquivalent: FlowColor? {
        switch self {
        case .dark:
            return .dark
        case .green:
            return .green
        case .blue:
            return .blue
        case .orange:
            return .orange
        case .red:
            return .red
        case .empty:
            return .empty
        default:
            return nil
        }
    }

    /// Port of `Modifier.isRotating()`.
    public var isRotating: Bool {
        switch self {
        case .rotateDown, .rotateUp, .rotateLeft, .rotateRight:
            return true
        default:
            return false
        }
    }

    /// Port of `Modifier.rotate()`.
    public func rotate() -> Modifier {
        switch self {
        case .rotateUp:
            return .rotateRight
        case .rotateRight:
            return .rotateDown
        case .rotateLeft:
            return .rotateUp
        case .rotateDown:
            return .rotateLeft
        default:
            return .transparent
        }
    }

    /// Whether tapping this modifier triggers a Filler in `Filler.get(...)`.
    public var isInteractive: Bool {
        switch self {
        case .flood, .bomb, .up, .right, .left, .down,
             .rotateUp, .rotateRight, .rotateLeft, .rotateDown:
            return true
        default:
            return false
        }
    }

    /// Pre-rotation direction vector `(dx, dy)` used by `Filler.get(...)`.
    public var directionVector: (dx: Int, dy: Int)? {
        switch self {
        case .up, .rotateUp:
            return (0, -1)
        case .right, .rotateRight:
            return (1, 0)
        case .left, .rotateLeft:
            return (-1, 0)
        case .down, .rotateDown:
            return (0, 1)
        default:
            return nil
        }
    }

    /// Human-readable English label for UI legends and accessibility.
    public var displayName: String {
        switch self {
        case .dark: return "Dark"
        case .green: return "Green"
        case .blue: return "Blue"
        case .orange: return "Orange"
        case .red: return "Red"
        case .empty: return "White"
        case .transparent: return "Transparent"
        case .flood: return "Flood Fill"
        case .bomb: return "Bomb Fill"
        case .up: return "Fill Up"
        case .right: return "Fill Right"
        case .left: return "Fill Left"
        case .down: return "Fill Down"
        case .rotateUp: return "Rotate Arrow Up"
        case .rotateRight: return "Rotate Arrow Right"
        case .rotateLeft: return "Rotate Arrow Left"
        case .rotateDown: return "Rotate Arrow Down"
        }
    }
}
