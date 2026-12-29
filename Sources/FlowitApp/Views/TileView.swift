// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

/// Renders a single Flowit cell faithfully reproducing upstream composited `LevelDrawer` planes:
/// 1. Base `color` tile plane (solid color square, or empty/transparent).
/// 2. Modifier overlay plane:
///    - Colored modifiers (`dark`, `green`, `blue`, `orange`, `red`): white outer border + colored inner square.
///    - `empty`: crisp white square (bordered subtly for contrast on empty targets).
///    - `up`/`right`/`left`/`down`: bold white directional chevron arrow.
///    - `rotateUp`/`rotateRight`/`rotateLeft`/`rotateDown`: curved rotation badge + directional chevron.
///    - `flood`: white circle ring (matches upstream `texture_colorscheme` FLOOD tile).
///    - `bomb`: white circular/octagonal burst (matches upstream `BOMB` tile).
///    - `transparent`: nothing drawn.
struct TileView: View {
    let field: Field
    let scheme: FlowitColorScheme
    let size: CGFloat
    let isTouched: Bool
    let isHinted: Bool
    let accessibilityID: String?
    let onTap: () -> Void

    init(
        field: Field,
        scheme: FlowitColorScheme,
        size: CGFloat,
        isTouched: Bool,
        isHinted: Bool,
        accessibilityID: String? = nil,
        onTap: @escaping () -> Void
    ) {
        self.field = field
        self.scheme = scheme
        self.size = size
        self.isTouched = isTouched
        self.isHinted = isHinted
        self.accessibilityID = accessibilityID
        self.onTap = onTap
    }

    var body: some View {
        ZStack {
            // Base color plane
            if field.color != .empty {
                Rectangle()
                    .fill(scheme.fillColor(for: field.color))
                    .frame(width: size * 0.86, height: size * 0.86)
                    .shadow(color: Color.black.opacity(0.08), radius: 2, x: 0, y: 1)
            }

            // Modifier overlay plane
            modifierOverlay
                .frame(width: size * 0.86, height: size * 0.86)
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
        .onTapGesture(perform: onTap)
        .overlay(
            Group {
                if isHinted {
                    RoundedRectangle(cornerRadius: size * 0.14)
                        .stroke(Color.yellow, lineWidth: 4)
                        .scaleEffect(0.96)
                        .shadow(color: Color.black.opacity(0.35), radius: 4)
                }
            }
        )
        .scaleEffect(isTouched ? 1.04 : 1.0)
        .animation(.spring(response: 0.24, dampingFraction: 0.65), value: isTouched)
        .animation(.easeInOut(duration: 0.2), value: field.modifier)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
        .accessibilityAddTraits(field.modifier.isInteractive ? .isButton : [])
        .accessibilityIdentifier(accessibilityID ?? "")
    }

    private var accessibilityDescription: String {
        let colorLabel = field.color == .empty ? "Empty cell" : "\(field.color.rawValue.capitalized) cell"
        return "\(colorLabel), \(field.modifier.displayName)"
    }

    @ViewBuilder
    private var modifierOverlay: some View {
        switch field.modifier {
        case .transparent:
            EmptyView()

        case .dark, .green, .blue, .orange, .red:
            ZStack {
                Rectangle()
                    .fill(scheme.emptyFillColor)
                Rectangle()
                    .fill(scheme.fillColor(for: field.modifier.colorEquivalent ?? .empty))
                    .padding(size * 0.07)
            }
            .frame(width: size * 0.76, height: size * 0.76)

        case .empty:
            Rectangle()
                .fill(scheme.emptyFillColor)
                .frame(width: size * 0.76, height: size * 0.76)

        case .up, .right, .left, .down:
            DirectionalArrowShape(direction: direction(for: field.modifier))
                .fill(Color.white)
                .frame(width: size * 0.50, height: size * 0.50)
                .shadow(color: Color.black.opacity(0.18), radius: 1, x: 0, y: 1)

        case .rotateUp, .rotateRight, .rotateLeft, .rotateDown:
            ZStack {
                RotateBadgeShape()
                    .stroke(Color.white.opacity(0.9), style: StrokeStyle(lineWidth: max(2.0, size * 0.065), lineCap: .round, lineJoin: .round))
                    .frame(width: size * 0.62, height: size * 0.62)
                DirectionalArrowShape(direction: direction(for: field.modifier))
                    .fill(Color.white)
                    .frame(width: size * 0.30, height: size * 0.30)
                    .offset(x: size * 0.02, y: size * 0.02)
            }
            .shadow(color: Color.black.opacity(0.18), radius: 1, x: 0, y: 1)

        case .flood:
            Circle()
                .stroke(Color.white, style: StrokeStyle(lineWidth: max(2.8, size * 0.09)))
                .frame(width: size * 0.56, height: size * 0.56)
                .shadow(color: Color.black.opacity(0.18), radius: 1, x: 0, y: 1)

        case .bomb:
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.18)
                    .fill(Color.white)
                    .frame(width: size * 0.44, height: size * 0.44)
                Circle()
                    .fill(scheme.fillColor(for: field.color))
                    .frame(width: size * 0.18, height: size * 0.18)
            }
            .shadow(color: Color.black.opacity(0.18), radius: 1, x: 0, y: 1)
        }
    }

    private func direction(for modifier: Modifier) -> ArrowDirection {
        switch modifier {
        case .up, .rotateUp: return .up
        case .right, .rotateRight: return .right
        case .left, .rotateLeft: return .left
        case .down, .rotateDown: return .down
        default: return .right
        }
    }
}

enum ArrowDirection {
    case up, down, left, right
}

struct DirectionalArrowShape: Shape {
    let direction: ArrowDirection

    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()
        switch direction {
        case .right:
            path.move(to: CGPoint(x: w * 0.15, y: h * 0.10))
            path.addLine(to: CGPoint(x: w * 0.88, y: h * 0.50))
            path.addLine(to: CGPoint(x: w * 0.15, y: h * 0.90))
            path.addLine(to: CGPoint(x: w * 0.15, y: h * 0.68))
            path.addLine(to: CGPoint(x: w * 0.48, y: h * 0.50))
            path.addLine(to: CGPoint(x: w * 0.15, y: h * 0.32))
            path.closeSubpath()
        case .left:
            path.move(to: CGPoint(x: w * 0.85, y: h * 0.10))
            path.addLine(to: CGPoint(x: w * 0.12, y: h * 0.50))
            path.addLine(to: CGPoint(x: w * 0.85, y: h * 0.90))
            path.addLine(to: CGPoint(x: w * 0.85, y: h * 0.68))
            path.addLine(to: CGPoint(x: w * 0.52, y: h * 0.50))
            path.addLine(to: CGPoint(x: w * 0.85, y: h * 0.32))
            path.closeSubpath()
        case .up:
            path.move(to: CGPoint(x: w * 0.10, y: h * 0.85))
            path.addLine(to: CGPoint(x: w * 0.50, y: h * 0.12))
            path.addLine(to: CGPoint(x: w * 0.90, y: h * 0.85))
            path.addLine(to: CGPoint(x: w * 0.68, y: h * 0.85))
            path.addLine(to: CGPoint(x: w * 0.50, y: h * 0.52))
            path.addLine(to: CGPoint(x: w * 0.32, y: h * 0.85))
            path.closeSubpath()
        case .down:
            path.move(to: CGPoint(x: w * 0.10, y: h * 0.15))
            path.addLine(to: CGPoint(x: w * 0.50, y: h * 0.88))
            path.addLine(to: CGPoint(x: w * 0.90, y: h * 0.15))
            path.addLine(to: CGPoint(x: w * 0.68, y: h * 0.15))
            path.addLine(to: CGPoint(x: w * 0.50, y: h * 0.48))
            path.addLine(to: CGPoint(x: w * 0.32, y: h * 0.15))
            path.closeSubpath()
        }
        return path
    }
}

struct RotateBadgeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) * 0.44
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-45),
            endAngle: .degrees(255),
            clockwise: false
        )
        return path
    }
}
