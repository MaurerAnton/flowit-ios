// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

struct LevelSelectView: View {
    @EnvironmentObject private var app: AppViewModel
    let packID: PackID

    private var scheme: FlowitColorScheme { app.colorScheme }

    private var pack: LevelPack {
        app.catalog.pack(for: packID)
    }

    var body: some View {
        let columns = [
            GridItem(.flexible(), spacing: 14),
            GridItem(.flexible(), spacing: 14),
            GridItem(.flexible(), spacing: 14)
        ]

        VStack(spacing: 0) {
            FlowitTopBar(
                title: "\(packID.title) (\(pack.size))",
                scheme: scheme,
                leadingTitle: "Back",
                leadingIdentifier: "levelselect_back_button",
                onLeading: { app.goBack() },
                trailingTitle: nil,
                trailingIdentifier: nil,
                onTrailing: nil
            )

            // Pack summary strip
            HStack {
                let solved = app.store.solvedCount(in: pack)
                let perfect = app.store.perfectCount(in: pack)
                Label("\(solved)/\(pack.size) Solved", systemImage: "checkmark.circle.fill")
                    .foregroundColor(scheme.greenColor)
                Spacer()
                Label("\(perfect) Optimal", systemImage: "star.fill")
                    .foregroundColor(scheme.orangeColor)
            }
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .padding(.horizontal, 20)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.65))

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVGrid(columns: columns, spacing: 16) {
                        ForEach(pack.levels) { level in
                            let solved = app.store.isSolved(levelNumber: level.number)
                            let perfect = app.store.isPerfect(level)
                            let playable = app.store.isPlayable(level, catalog: app.catalog)
                            let best = app.store.loadSteps(levelNumber: level.number)

                            LevelGridTile(
                                level: level,
                                indexNumber: level.indexInPack + 1,
                                solved: solved,
                                perfect: perfect,
                                playable: playable,
                                bestSteps: best,
                                scheme: scheme,
                                onTap: {
                                    app.store.saveScrollOffset(Double(level.indexInPack), for: packID)
                                    app.openLevel(level)
                                }
                            )
                            .id(level.indexInPack)
                            .onAppear {
                                // Track furthest visible row index for per-pack scroll state restoration
                                if level.indexInPack % 3 == 0 {
                                    app.store.saveScrollOffset(Double(level.indexInPack), for: packID)
                                }
                            }
                            .accessibilityIdentifier("level_cell_\(level.indexInPack)")
                            .accessibilityLabel("Level \(level.indexInPack + 1), \(solved ? (perfect ? "optimal" : "solved") : (playable ? "available" : "locked"))")
                        }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 18)
                    .padding(.bottom, 28)
                }
                .onAppear {
                    if let saved = app.store.scrollOffset(for: packID) {
                        let target = max(0, min(pack.size - 1, Int(saved.rounded())))
                        if target > 0 {
                            proxy.scrollTo(target, anchor: .top)
                        }
                    }
                }
            }
        }
    }
}

private struct LevelGridTile: View {
    let level: Level
    let indexNumber: Int
    let solved: Bool
    let perfect: Bool
    let playable: Bool
    let bestSteps: Int
    let scheme: FlowitColorScheme
    let onTap: () -> Void

    private var tileFill: Color {
        if solved {
            return perfect ? scheme.perfectTileColor : scheme.completedTileColor
        } else if !playable {
            return scheme.lockedTileColor
        } else {
            return scheme.accentColor
        }
    }

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 4) {
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(tileFill)
                        .aspectRatio(1, contentMode: .fit)
                        .shadow(color: Color.black.opacity(playable ? 0.12 : 0.04), radius: 4, x: 0, y: 2)

                    VStack(spacing: 4) {
                        if !playable && !solved {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(.white.opacity(0.9))
                        } else {
                            Text("\(indexNumber)")
                                .font(.system(size: 24, weight: .heavy, design: .rounded))
                                .foregroundColor(.white)

                            if solved {
                                HStack(spacing: 3) {
                                    Image(systemName: perfect ? "star.fill" : "checkmark.circle.fill")
                                        .font(.system(size: 13, weight: .bold))
                                    Text("\(bestSteps)")
                                        .font(.system(size: 12, weight: .bold, design: .rounded))
                                }
                                .foregroundColor(Color.white.opacity(0.95))
                            } else if level.optimalSteps > 0 {
                                Text("\(level.width)x\(level.height)")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color.white.opacity(0.82))
                            }
                        }
                    }
                }

                if playable || solved {
                    Text(level.optimalSteps > 0 ? "Opt: \(level.optimalSteps)" : "Free")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.5))
                } else {
                    Text("Locked")
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.4))
                }
            }
        }
        .buttonStyle(PressableButtonStyle())
    }
}
