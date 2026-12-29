// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import SwiftUI

/// Exact palette values sampled from upstream `texture_colorscheme_0.png` and `texture_colorscheme_1.png`.
public struct FlowitColorScheme: Equatable, Sendable {
    public let index: Int
    public let name: String
    public let isColorblind: Bool
    public let backgroundHex: UInt32
    public let headerHex: UInt32
    public let accentHex: UInt32
    public let darkHex: UInt32
    public let greenHex: UInt32
    public let blueHex: UInt32
    public let orangeHex: UInt32
    public let redHex: UInt32
    public let emptyFillHex: UInt32
    public let borderStrokeHex: UInt32
    public let lockedTileHex: UInt32
    public let completedTileHex: UInt32
    public let perfectTileHex: UInt32

    public static let all: [FlowitColorScheme] = [
        FlowitColorScheme(
            index: 0,
            name: "Classic",
            isColorblind: false,
            backgroundHex: 0xEEEEEE,
            headerHex: 0x488DD4,
            accentHex: 0x488DD4,
            darkHex: 0x7D6A6C,
            greenHex: 0x689F38,
            blueHex: 0x68A6E5,
            orangeHex: 0xF6CA18,
            redHex: 0xF51518,
            emptyFillHex: 0xFFFFFF,
            borderStrokeHex: 0xFFFFFF,
            lockedTileHex: 0xBDBDBD,
            completedTileHex: 0x5C9BE0,
            perfectTileHex: 0x689F38
        ),
        FlowitColorScheme(
            index: 1,
            name: "Colorblind",
            isColorblind: true,
            backgroundHex: 0xEEEEEE,
            headerHex: 0x006EAD,
            accentHex: 0x005585,
            darkHex: 0x9B9B9B,
            greenHex: 0x005585,
            blueHex: 0x59BBF2,
            orangeHex: 0xF6CA18,
            redHex: 0xBF4B00,
            emptyFillHex: 0xFFFFFF,
            borderStrokeHex: 0xFFFFFF,
            lockedTileHex: 0xBDBDBD,
            completedTileHex: 0x59BBF2,
            perfectTileHex: 0x005585
        )
    ]

    public static func scheme(at index: Int) -> FlowitColorScheme {
        guard index >= 0 && index < all.count else {
            return all[0]
        }
        return all[index]
    }

    public static func color(hex: UInt32) -> Color {
        let r = Double((hex >> 16) & 0xFF) / 255.0
        let g = Double((hex >> 8) & 0xFF) / 255.0
        let b = Double(hex & 0xFF) / 255.0
        return Color(red: r, green: g, blue: b)
    }

    public var backgroundColor: Color { Self.color(hex: backgroundHex) }
    public var headerColor: Color { Self.color(hex: headerHex) }
    public var accentColor: Color { Self.color(hex: accentHex) }
    public var darkColor: Color { Self.color(hex: darkHex) }
    public var greenColor: Color { Self.color(hex: greenHex) }
    public var blueColor: Color { Self.color(hex: blueHex) }
    public var orangeColor: Color { Self.color(hex: orangeHex) }
    public var redColor: Color { Self.color(hex: redHex) }
    public var emptyFillColor: Color { Self.color(hex: emptyFillHex) }
    public var borderStrokeColor: Color { Self.color(hex: borderStrokeHex) }
    public var lockedTileColor: Color { Self.color(hex: lockedTileHex) }
    public var completedTileColor: Color { Self.color(hex: completedTileHex) }
    public var perfectTileColor: Color { Self.color(hex: perfectTileHex) }

    public func fillColor(for color: FlowColor) -> Color {
        switch color {
        case .dark: return darkColor
        case .green: return greenColor
        case .blue: return blueColor
        case .orange: return orangeColor
        case .red: return redColor
        case .empty: return emptyFillColor
        }
    }

    public func borderColor(for color: FlowColor) -> Color {
        switch color {
        case .dark: return darkColor
        case .green: return greenColor
        case .blue: return blueColor
        case .orange: return orangeColor
        case .red: return redColor
        case .empty: return .clear
        }
    }

    /// Symbol overlay color for tile modifier indicators.
    public func modifierSymbolColor(for modifier: Modifier) -> Color {
        switch modifier {
        case .dark, .green, .blue, .orange, .red, .empty,
             .up, .right, .left, .down,
             .rotateUp, .rotateRight, .rotateLeft, .rotateDown,
             .flood, .bomb:
            return .white
        case .transparent:
            return .clear
        }
    }
}
