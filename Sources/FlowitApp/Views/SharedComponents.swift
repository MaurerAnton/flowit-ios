// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

/// Reusable top navigation bar matching Flowit's clean blue/euro-style chrome.
struct FlowitTopBar: View {
    let title: String
    let scheme: FlowitColorScheme
    let leadingTitle: String?
    let leadingIdentifier: String?
    let onLeading: (() -> Void)?
    let trailingTitle: String?
    let trailingIdentifier: String?
    let onTrailing: (() -> Void)?

    var body: some View {
        HStack(spacing: 12) {
            if let leadingTitle, let onLeading {
                Button(action: onLeading) {
                    HStack(spacing: 4) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 14, weight: .bold))
                        Text(leadingTitle)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(Color.white.opacity(0.2))
                    )
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier(leadingIdentifier ?? "topbar_leading")
            } else {
                Color.clear.frame(width: 68, height: 1)
            }

            Spacer()

            Text(title)
                .font(.system(size: 18, weight: .heavy, design: .rounded))
                .foregroundColor(.white)
                .tracking(0.8)
                .lineLimit(1)
                .accessibilityIdentifier("topbar_title")

            Spacer()

            if let trailingTitle, let onTrailing {
                Button(action: onTrailing) {
                    Text(trailingTitle)
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            Capsule()
                                .fill(Color.white.opacity(0.2))
                        )
                }
                .buttonStyle(PressableButtonStyle())
                .accessibilityIdentifier(trailingIdentifier ?? "topbar_trailing")
            } else {
                Color.clear.frame(width: 68, height: 1)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(scheme.headerColor.ignoresSafeArea(edges: .top))
    }
}
