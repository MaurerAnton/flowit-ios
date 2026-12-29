// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

struct TutorialView: View {
    @EnvironmentObject private var app: AppViewModel

    private var scheme: FlowitColorScheme { app.colorScheme }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            FlowitTopBar(
                title: "HOW TO PLAY",
                scheme: scheme,
                leadingTitle: "Back",
                leadingIdentifier: "tutorial_back_button",
                onLeading: { app.goBack() },
                trailingTitle: app.tutorialPage == 1 ? "Next" : "Play",
                trailingIdentifier: "tutorial_next_button",
                onTrailing: { app.advanceTutorial() }
            )

            ScrollView {
                VStack(spacing: 20) {
                    // Page indicator dots
                    HStack(spacing: 8) {
                        Circle()
                            .fill(app.tutorialPage == 1 ? scheme.accentColor : scheme.accentColor.opacity(0.25))
                            .frame(width: 10, height: 10)
                        Circle()
                            .fill(app.tutorialPage == 2 ? scheme.accentColor : scheme.accentColor.opacity(0.25))
                            .frame(width: 10, height: 10)
                    }
                    .padding(.top, 18)

                    if app.tutorialPage == 1 {
                        page1Content
                    } else {
                        page2Content
                    }

                    // Primary bottom action
                    Button {
                        app.advanceTutorial()
                    } label: {
                        Text(app.tutorialPage == 1 ? "NEXT" : "START PLAYING")
                            .font(.system(size: 18, weight: .heavy, design: .rounded))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                RoundedRectangle(cornerRadius: 14)
                                    .fill(scheme.accentColor)
                            )
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("tutorial_primary_button")
                    .padding(.horizontal, 24)

                    Button {
                        app.skipTutorial()
                    } label: {
                        Text("Skip Tutorial")
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundColor(scheme.accentColor)
                            .padding(.vertical, 6)
                    }
                    .accessibilityIdentifier("tutorial_skip_button")
                    .padding(.bottom, 24)
                }
            }
        }
    }

    // MARK: - Page 1: Fill all boxes with the color of their border

    private var page1Content: some View {
        VStack(spacing: 18) {
            Text("Fill all boxes with the color of their border!")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .multilineTextAlignment(.center)
                .foregroundColor(Color.black.opacity(0.8))
                .padding(.horizontal, 20)
                .accessibilityIdentifier("tutorial_page1_title")

            // Before -> After visual diagram matching upstream tutorial screen 1
            HStack(spacing: 16) {
                DemoMiniBoard(
                    cells: [
                        (FlowColor.blue, Modifier.empty), (FlowColor.empty, Modifier.transparent), (FlowColor.empty, Modifier.transparent),
                        (FlowColor.blue, Modifier.empty), (FlowColor.empty, Modifier.transparent), (FlowColor.empty, Modifier.transparent),
                        (FlowColor.blue, Modifier.empty), (FlowColor.red, Modifier.down), (FlowColor.green, Modifier.empty),
                        (FlowColor.blue, Modifier.empty), (FlowColor.red, Modifier.empty), (FlowColor.green, Modifier.empty),
                        (FlowColor.blue, Modifier.up), (FlowColor.red, Modifier.empty), (FlowColor.green, Modifier.up)
                    ],
                    columns: 3,
                    scheme: scheme
                )

                Image(systemName: "chevron.forward.2")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(Color.black.opacity(0.55))

                DemoMiniBoard(
                    cells: [
                        (FlowColor.blue, Modifier.blue), (FlowColor.empty, Modifier.transparent), (FlowColor.empty, Modifier.transparent),
                        (FlowColor.blue, Modifier.blue), (FlowColor.empty, Modifier.transparent), (FlowColor.empty, Modifier.transparent),
                        (FlowColor.blue, Modifier.blue), (FlowColor.red, Modifier.red), (FlowColor.green, Modifier.green),
                        (FlowColor.blue, Modifier.blue), (FlowColor.red, Modifier.red), (FlowColor.green, Modifier.green),
                        (FlowColor.blue, Modifier.up), (FlowColor.red, Modifier.red), (FlowColor.green, Modifier.up)
                    ],
                    columns: 3,
                    scheme: scheme
                )
            }
            .padding(.vertical, 8)

            VStack(alignment: .leading, spacing: 10) {
                TutorialRuleRow(
                    icon: "hand.tap.fill",
                    text: "Tap a special box to push its fill color in its arrow direction or spread around it.",
                    scheme: scheme
                )
                TutorialRuleRow(
                    icon: "arrow.triangle.2.circlepath",
                    text: "If there is no empty box to fill ahead, tapping pushes the fill back out to white.",
                    scheme: scheme
                )
                TutorialRuleRow(
                    icon: "star.fill",
                    text: "Solve every level in as few moves as possible to earn a perfect star.",
                    scheme: scheme
                )
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.85))
            )
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Page 2: Special boxes

    private var page2Content: some View {
        VStack(spacing: 16) {
            Text("Special Boxes")
                .font(.system(size: 22, weight: .heavy, design: .rounded))
                .foregroundColor(Color.black.opacity(0.8))
                .accessibilityIdentifier("tutorial_page2_title")

            VStack(spacing: 12) {
                SpecialBoxLegendRow(
                    color: .blue,
                    modifier: .right,
                    title: "Directional Arrows (Up / Right / Left / Down)",
                    description: "Fills all contiguous empty boxes in one direction.",
                    scheme: scheme
                )

                SpecialBoxLegendRow(
                    color: .blue,
                    modifier: .flood,
                    title: "Flood (Circle Ring)",
                    description: "Fills the entire connected region of empty boxes around it.",
                    scheme: scheme
                )

                SpecialBoxLegendRow(
                    color: .red,
                    modifier: .bomb,
                    title: "Bomb",
                    description: "Fills the 3x3 neighborhood around it (skipping transparent walls).",
                    scheme: scheme
                )

                SpecialBoxLegendRow(
                    color: .green,
                    modifier: .rotateRight,
                    title: "Rotating Arrows",
                    description: "Fires first, then rotates 90° clockwise for the next tap.",
                    scheme: scheme
                )
            }
            .padding(.horizontal, 20)
        }
    }
}

private struct DemoMiniBoard: View {
    let cells: [(FlowColor, Modifier)]
    let columns: Int
    let scheme: FlowitColorScheme

    var body: some View {
        let cellSize: CGFloat = 34
        let rows = (cells.count + columns - 1) / columns
        VStack(spacing: 4) {
            ForEach(0..<rows, id: \.self) { r in
                HStack(spacing: 4) {
                    ForEach(0..<columns, id: \.self) { c in
                        let idx = r * columns + c
                        if idx < cells.count {
                            let item = cells[idx]
                            TileView(
                                field: Field(color: item.0, modifier: item.1),
                                scheme: scheme,
                                size: cellSize,
                                isTouched: false,
                                isHinted: false,
                                onTap: {}
                            )
                        }
                    }
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.white.opacity(0.75))
        )
    }
}

private struct TutorialRuleRow: View {
    let icon: String
    let text: String
    let scheme: FlowitColorScheme

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(scheme.accentColor)
                .frame(width: 24)
            Text(text)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundColor(Color.black.opacity(0.78))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

private struct SpecialBoxLegendRow: View {
    let color: FlowColor
    let modifier: Modifier
    let title: String
    let description: String
    let scheme: FlowitColorScheme

    var body: some View {
        HStack(spacing: 14) {
            TileView(
                field: Field(color: color, modifier: modifier),
                scheme: scheme,
                size: 56,
                isTouched: false,
                isHinted: false,
                onTap: {}
            )
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundColor(Color.black.opacity(0.85))
                Text(description)
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(Color.black.opacity(0.6))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(Color.white.opacity(0.85))
        )
    }
}
