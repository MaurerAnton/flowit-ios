// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

struct LevelPackSelectView: View {
    @EnvironmentObject private var app: AppViewModel

    private var scheme: FlowitColorScheme { app.colorScheme }

    var body: some View {
        VStack(spacing: 0) {
            FlowitTopBar(
                title: "SELECT LEVEL PACK",
                scheme: scheme,
                leadingTitle: "Back",
                leadingIdentifier: "packselect_back_button",
                onLeading: { app.goBack() },
                trailingTitle: nil,
                trailingIdentifier: nil,
                onTrailing: nil
            )

            ScrollView {
                VStack(spacing: 16) {
                    ForEach(PackID.allCases) { packID in
                        let stats = app.packStats(for: packID)
                        PackCardView(
                            packID: packID,
                            stats: stats,
                            unlocked: isPackUnlocked(packID),
                            scheme: scheme,
                            onTap: {
                                if isPackUnlocked(packID) {
                                    app.openPack(packID)
                                } else {
                                    app.soundPlayer.play(.click, enabled: app.store.isVolumeOn)
                                }
                            }
                        )
                        .accessibilityIdentifier("pack_button_\(packID.title.lowercased())")
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 28)
            }
        }
    }

    private func isPackUnlocked(_ packID: PackID) -> Bool {
        guard let firstLevel = app.catalog.pack(for: packID).levels.first else {
            return false
        }
        return app.store.isPlayable(firstLevel, catalog: app.catalog)
            || app.store.solvedCount(in: app.catalog.pack(for: packID)) > 0
    }
}

private struct PackCardView: View {
    let packID: PackID
    let stats: PackStats
    let unlocked: Bool
    let scheme: FlowitColorScheme
    let onTap: () -> Void

    private var packAccent: Color {
        switch packID {
        case .easy: return scheme.greenColor
        case .medium: return scheme.blueColor
        case .hard: return scheme.redColor
        case .community: return scheme.orangeColor
        }
    }

    private var packIcon: String {
        switch packID {
        case .easy: return "leaf.fill"
        case .medium: return "sparkles"
        case .hard: return "flame.fill"
        case .community: return "person.3.fill"
        }
    }

    private var unlockRequirement: String {
        switch packID {
        case .easy, .medium:
            return "Solve Level 1 of Easy to unlock"
        case .hard, .community:
            return "Solve Level 1 of Medium to unlock"
        }
    }

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(packAccent.opacity(unlocked ? 1.0 : 0.45))
                            .frame(width: 52, height: 52)
                        Image(systemName: unlocked ? packIcon : "lock.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundColor(.white)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(packID.title)
                            .font(.system(size: 20, weight: .heavy, design: .rounded))
                            .foregroundColor(Color.black.opacity(unlocked ? 0.88 : 0.45))
                            .tracking(1.0)
                        Text(unlocked ? packID.subtitle : unlockRequirement)
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.58))
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                    }

                    Spacer()

                    if unlocked {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Color.black.opacity(0.3))
                    }
                }

                // Progress bar
                VStack(alignment: .leading, spacing: 6) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Color.black.opacity(0.08))
                                .frame(height: 8)
                            Capsule()
                                .fill(packAccent.opacity(unlocked ? 1.0 : 0.35))
                                .frame(width: max(0, geo.size.width * stats.completionFraction), height: 8)
                        }
                    }
                    .frame(height: 8)

                    HStack {
                        Text("\(stats.solvedLevels) / \(stats.totalLevels) solved")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.65))
                        Spacer()
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 12))
                                .foregroundColor(scheme.orangeColor)
                            Text("\(stats.perfectLevels) optimal")
                                .font(.system(size: 13, weight: .semibold, design: .rounded))
                                .foregroundColor(Color.black.opacity(0.65))
                        }
                    }
                }
            }
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 18)
                    .fill(Color.white.opacity(0.88))
                    .shadow(color: Color.black.opacity(0.07), radius: 5, x: 0, y: 2)
            )
        }
        .buttonStyle(PressableButtonStyle())
    }
}
