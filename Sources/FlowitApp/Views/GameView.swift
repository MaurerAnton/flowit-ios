// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

/// Full Game screen mirroring `GameState.java`:
/// - Top bar: Back, Restart, Steps / Best / Optimal counters, Solved badge
/// - Responsive board layout: 5x6 or 6x8 board scaled cleanly to screen
/// - Action strip: Undo, Hint, Previous / Next Level
/// - Win dialog overlay with Next Level and Replay buttons
/// - Locked overlay when level is locked behind progression
struct GameView: View {
    @EnvironmentObject private var app: AppViewModel
    @ObservedObject var vm: GameViewModel

    private var scheme: FlowitColorScheme { app.colorScheme }

    init(vm: GameViewModel) {
        self.vm = vm
    }

    var body: some View {
        GeometryReader { geo in
            let topBarHeight: CGFloat = 64
            let actionBarHeight: CGFloat = 62
            let availableWidth = geo.size.width
            let availableHeight = max(200, geo.size.height - topBarHeight - actionBarHeight - 12)

            let cellByWidth = availableWidth / CGFloat(vm.width + 1)
            let cellByHeight = availableHeight / CGFloat(vm.height + 1)
            let cellSize = min(cellByWidth, cellByHeight)
            let boardWidth = CGFloat(vm.width) * cellSize
            let boardHeight = CGFloat(vm.height) * cellSize

            ZStack {
                scheme.backgroundColor.ignoresSafeArea()

                Color.clear
                    .frame(width: 1, height: 1)
                    .accessibilityElement()
                    .accessibilityIdentifier("game_screen")

                VStack(spacing: 0) {
                    gameHeaderBar(scheme: scheme)
                        .frame(height: topBarHeight)

                    Spacer(minLength: 6)

                    // Board container
                    ZStack {
                        boardGrid(cellSize: cellSize, boardWidth: boardWidth, boardHeight: boardHeight)
                            .frame(width: boardWidth, height: boardHeight)
                            .modifier(WiggleModifier(trigger: vm.wiggleTrigger))

                        if vm.isLocked {
                            lockedOverlay
                        }

                        if vm.isWon {
                            winOverlay
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Bottom controls
                    bottomActionBar(scheme: scheme)
                        .frame(height: actionBarHeight)
                        .padding(.bottom, 4)
                }
            }
        }
    }

    // MARK: - Header Bar (port of GameState top bar)

    private func gameHeaderBar(scheme: FlowitColorScheme) -> some View {
        HStack(spacing: 8) {
            // Back button
            GameIconButton(
                systemName: "chevron.left",
                label: "Back",
                identifier: "game_back_button",
                scheme: scheme,
                action: { app.navigateBackFromGame() }
            )

            // Restart button
            GameIconButton(
                systemName: "arrow.clockwise",
                label: "Restart",
                identifier: "game_restart_button",
                scheme: scheme,
                action: { vm.restart() }
            )

            Spacer(minLength: 4)

            // Steps / Best / Optimal metric pills (matching upstream 3 stacked numbers)
            HStack(spacing: 10) {
                MetricPill(
                    title: "STEPS",
                    value: "\(vm.stepsUsed)",
                    color: .white,
                    identifier: "game_steps_value"
                )
                MetricPill(
                    title: "BEST",
                    value: vm.bestStepsDisplay,
                    color: scheme.orangeColor,
                    identifier: "game_best_value"
                )
                MetricPill(
                    title: "OPT",
                    value: vm.optimalStepsDisplay,
                    color: Color.white.opacity(0.85),
                    identifier: "game_opt_value"
                )
            }

            Spacer(minLength: 4)

            // Solved indicator badge (3,10 in upstream texture)
            ZStack {
                Circle()
                    .fill(vm.isWon ? Color.white : Color.white.opacity(0.2))
                    .frame(width: 38, height: 38)
                Image(systemName: vm.isOptimalSolved ? "star.fill" : "checkmark")
                    .font(.system(size: 17, weight: .heavy))
                    .foregroundColor(vm.isWon ? scheme.perfectTileColor : Color.white.opacity(0.75))
            }
            .scaleEffect(vm.isWon ? 1.08 : 0.95)
            .animation(.spring(response: 0.3, dampingFraction: 0.55), value: vm.isWon)
            .accessibilityIdentifier("game_solved_badge")

            // Next level quick button (1,10 in upstream texture)
            GameIconButton(
                systemName: "chevron.right",
                label: "Next",
                identifier: "game_top_next_button",
                scheme: scheme,
                action: { app.navigateNextLevelInGame() }
            )
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(scheme.headerColor.ignoresSafeArea(edges: .top))
    }

    // MARK: - Board Grid

    private func boardGrid(cellSize: CGFloat, boardWidth: CGFloat, boardHeight: CGFloat) -> some View {
        let pendingCoords = Set(vm.activeWaves.map(\.coord))
        return VStack(spacing: 0) {
            ForEach(0..<vm.height, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(0..<vm.width, id: \.self) { col in
                        let field = vm.fieldAt(col: col, row: row)
                        let coord = GridCoord(col: col, row: row)
                        TileView(
                            field: field,
                            scheme: scheme,
                            size: cellSize,
                            isTouched: pendingCoords.contains(coord) || vm.lastTouchedCoord == coord,
                            isHinted: vm.highlightedHintCoord == coord,
                            accessibilityID: "tile_\(col)_\(row)",
                            onTap: {
                                vm.tapCell(col: col, row: row)
                            }
                        )
                    }
                }
            }
        }
        .padding(0)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.35))
                .padding(-6)
        )
        .frame(width: boardWidth, height: boardHeight)
    }

    // MARK: - Bottom Action Bar

    private func bottomActionBar(scheme: FlowitColorScheme) -> some View {
        HStack(spacing: 14) {
            ActionChipButton(
                title: "Prev",
                systemName: "chevron.left.circle.fill",
                disabled: !vm.hasPreviousLevel,
                identifier: "game_prev_button",
                scheme: scheme,
                action: { app.navigatePreviousLevelInGame() }
            )

            ActionChipButton(
                title: "Undo",
                systemName: "arrow.uturn.backward.circle.fill",
                disabled: !vm.canUndo,
                identifier: "game_undo_button",
                scheme: scheme,
                action: { vm.undo() }
            )

            ActionChipButton(
                title: "Hint",
                systemName: "lightbulb.fill",
                disabled: vm.isWon || vm.isLocked,
                identifier: "game_hint_button",
                scheme: scheme,
                action: { vm.requestHint() }
            )

            ActionChipButton(
                title: "Next",
                systemName: "chevron.right.circle.fill",
                disabled: !vm.hasNextLevel,
                identifier: "game_next_button",
                scheme: scheme,
                action: { app.navigateNextLevelInGame() }
            )
        }
        .padding(.horizontal, 16)
    }

    // MARK: - Win Overlay

    private var winOverlay: some View {
        VStack(spacing: 14) {
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("game_win_dialog")

            HStack(spacing: 8) {
                Image(systemName: vm.isOptimalSolved ? "star.circle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 32, weight: .bold))
                    .foregroundColor(vm.isOptimalSolved ? scheme.orangeColor : scheme.greenColor)
                Text(vm.isOptimalSolved ? "PERFECT!" : "SOLVED!")
                    .font(.system(size: 26, weight: .heavy, design: .rounded))
                    .foregroundColor(Color.black.opacity(0.85))
            }

            Text("Level \(vm.level.indexInPack + 1) completed in \(vm.stepsUsed) step\(vm.stepsUsed == 1 ? "" : "s")")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(Color.black.opacity(0.65))
                .multilineTextAlignment(.center)
                .accessibilityIdentifier("game_win_message")

            if vm.isNewBest {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.circle.fill")
                    Text("New Best Score!")
                }
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(scheme.greenColor)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule().fill(scheme.greenColor.opacity(0.14))
                )
                .accessibilityIdentifier("game_new_best_badge")
            }

            if vm.level.optimalSteps > 0 {
                Text(vm.isOptimalSolved
                     ? "Matched optimal \(vm.level.optimalSteps) steps"
                     : "Optimal: \(vm.level.optimalSteps) steps")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
                    .foregroundColor(Color.black.opacity(0.55))
            }

            HStack(spacing: 12) {
                Button {
                    vm.restart()
                } label: {
                    Text("Replay")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(scheme.accentColor)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(scheme.accentColor.opacity(0.14))
                        )
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("game_win_replay_button")

                Button {
                    vm.dismissWinAndAdvance()
                } label: {
                    Text(vm.hasNextLevel ? "Next Level" : "Level List")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .fill(scheme.accentColor)
                        )
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier("game_win_next_button")
            }
            .padding(.top, 4)
        }
        .padding(22)
        .frame(maxWidth: 310)
        .background(
            RoundedRectangle(cornerRadius: 22)
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.22), radius: 16, x: 0, y: 8)
        )
        .padding(16)
    }

    // MARK: - Locked Overlay

    private var lockedOverlay: some View {
        VStack(spacing: 12) {
            Color.clear
                .frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityIdentifier("game_locked_overlay")
            Image(systemName: "lock.fill")
                .font(.system(size: 34, weight: .bold))
                .foregroundColor(scheme.accentColor)
            Text("LEVEL LOCKED")
                .font(.system(size: 20, weight: .heavy, design: .rounded))
                .foregroundColor(Color.black.opacity(0.82))
            Text("Solve earlier levels in this pack to unlock this puzzle.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundColor(Color.black.opacity(0.6))
                .multilineTextAlignment(.center)
            Button {
                vm.restart()
            } label: {
                Text("Preview Board")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(scheme.accentColor)
                    )
            }
            .buttonStyle(PressableButtonStyle())
        }
        .padding(22)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(Color.white.opacity(0.95))
                .shadow(color: Color.black.opacity(0.18), radius: 12, x: 0, y: 6)
        )
    }
}

/// Host wrapper that observes `app.gameViewModel` safely inside `RootView`.
struct GameHostView: View {
    @EnvironmentObject private var app: AppViewModel

    var body: some View {
        if let vm = app.gameViewModel {
            GameView(vm: vm)
        } else {
            EmptyView()
        }
    }
}

private struct GameIconButton: View {
    let systemName: String
    let label: String
    let identifier: String
    let scheme: FlowitColorScheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 16, weight: .heavy))
                .foregroundColor(.white)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.white.opacity(0.2))
                )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel(label)
        .accessibilityIdentifier(identifier)
    }
}

private struct MetricPill: View {
    let title: String
    let value: String
    let color: Color
    let identifier: String

    var body: some View {
        VStack(spacing: 1) {
            Text(title)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .foregroundColor(Color.white.opacity(0.78))
                .tracking(0.6)
            Text(value)
                .font(.system(size: 16, weight: .heavy, design: .rounded))
                .foregroundColor(color)
                .monospacedDigit()
                .accessibilityIdentifier(identifier)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.black.opacity(0.14))
        )
    }
}

private struct ActionChipButton: View {
    let title: String
    let systemName: String
    let disabled: Bool
    let identifier: String
    let scheme: FlowitColorScheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: systemName)
                    .font(.system(size: 20, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold, design: .rounded))
            }
            .foregroundColor(disabled ? Color.black.opacity(0.28) : scheme.accentColor)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.white.opacity(disabled ? 0.45 : 0.92))
                    .shadow(color: Color.black.opacity(disabled ? 0 : 0.08), radius: 3, x: 0, y: 2)
            )
        }
        .disabled(disabled)
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier(identifier)
    }
}

/// Port of `GameState.wiggle()`: brief 0.95 -> 1.0 scale pulse on Restart when steps > 0.
private struct WiggleModifier: ViewModifier {
    let trigger: Int
    @State private var scale: CGFloat = 1.0

    func body(content: Content) -> some View {
        content
            .scaleEffect(scale)
            .onChange(of: trigger) { _ in
                withAnimation(.easeInOut(duration: 0.1)) {
                    scale = 0.95
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    withAnimation(.easeInOut(duration: 0.1)) {
                        scale = 1.0
                    }
                }
            }
    }
}
