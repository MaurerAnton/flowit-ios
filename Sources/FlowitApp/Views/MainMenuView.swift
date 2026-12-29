// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

struct MainMenuView: View {
    @EnvironmentObject private var app: AppViewModel

    private var scheme: FlowitColorScheme { app.colorScheme }

    var body: some View {
        GeometryReader { geo in
            let menuWidth = min(geo.size.width * 0.78, 360)
            let buttonHeight = menuWidth / 6.0
            let totalSolved = app.store.totalSolvedCount(in: app.catalog)
            let totalLevels = app.catalog.totalLevelCount

            VStack(spacing: 0) {
                Spacer(minLength: 24)

                // Flowit Logo Banner (port of upstream `logo` plane)
                VStack(spacing: 10) {
                    Text("FLOW IT!")
                        .font(.system(size: min(geo.size.width * 0.14, 56), weight: .heavy, design: .rounded))
                        .tracking(2)
                        .foregroundColor(scheme.accentColor)
                        .accessibilityIdentifier("main_title")

                    Text("Block Puzzle")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.45))
                        .accessibilityIdentifier("main_subtitle")
                }
                .padding(.bottom, 18)

                // Decorative live mini-flow glyph using upstream palette
                HStack(spacing: 8) {
                    MiniDemoTile(color: .blue, modifier: .up, scheme: scheme)
                    MiniDemoTile(color: .red, modifier: .down, scheme: scheme)
                    MiniDemoTile(color: .green, modifier: .up, scheme: scheme)
                    MiniDemoTile(color: .orange, modifier: .left, scheme: scheme)
                }
                .padding(.bottom, 36)

                Spacer(minLength: 16)

                // Primary menu buttons matching upstream screen proportion
                VStack(spacing: max(16, buttonHeight * 0.45)) {
                    FlowitMenuButton(
                        title: "START",
                        subtitle: app.store.hasSeenTutorial || app.store.isSolved(levelNumber: 0)
                            ? "Choose a Level Pack"
                            : "Quick Tutorial & Play",
                        icon: "play.fill",
                        scheme: scheme,
                        identifier: "menu_start_button",
                        action: { app.tapStart() }
                    )

                    FlowitMenuButton(
                        title: "SETTINGS",
                        subtitle: "Sound, Colorblind Mode & Progress",
                        icon: "gearshape.fill",
                        scheme: scheme,
                        identifier: "menu_settings_button",
                        action: { app.openSettings() }
                    )

                    FlowitMenuButton(
                        title: "HOW TO PLAY",
                        subtitle: "Tutorial & Special Boxes",
                        icon: "questionmark.circle.fill",
                        scheme: scheme,
                        identifier: "menu_tutorial_button",
                        action: { app.openTutorial() }
                    )
                }
                .frame(maxWidth: menuWidth)

                Spacer(minLength: 20)

                // Overall progress pill
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .foregroundColor(scheme.greenColor)
                    Text("\(totalSolved) / \(totalLevels) levels solved")
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.6))
                        .accessibilityIdentifier("main_progress_label")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(Color.white.opacity(0.85))
                )
                .padding(.bottom, 24)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }
}

private struct MiniDemoTile: View {
    let color: FlowColor
    let modifier: Modifier
    let scheme: FlowitColorScheme

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(scheme.fillColor(for: color))
                .frame(width: 42, height: 42)
            DirectionalArrowShape(direction: arrowDir)
                .fill(Color.white)
                .frame(width: 22, height: 22)
        }
        .shadow(color: Color.black.opacity(0.12), radius: 3, x: 0, y: 2)
    }

    private var arrowDir: ArrowDirection {
        switch modifier {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        default: return .right
        }
    }
}

struct FlowitMenuButton: View {
    let title: String
    let subtitle: String
    let icon: String
    let scheme: FlowitColorScheme
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white.opacity(0.22))
                        .frame(width: 42, height: 42)
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 20, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                        .tracking(1.2)
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(Color.white.opacity(0.88))
                        .lineLimit(1)
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.9))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(scheme.accentColor)
                    .shadow(color: scheme.accentColor.opacity(0.32), radius: 6, x: 0, y: 3)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier(identifier)
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
