// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var app: AppViewModel

    private var scheme: FlowitColorScheme { app.colorScheme }

    var body: some View {
        VStack(spacing: 0) {
            FlowitTopBar(
                title: "ABOUT & LICENSE",
                scheme: scheme,
                leadingTitle: "Back",
                leadingIdentifier: "about_back_button",
                onLeading: { app.goBack() },
                trailingTitle: nil,
                trailingIdentifier: nil,
                onTrailing: nil
            )

            ScrollView {
                VStack(spacing: 18) {
                    // App identity card
                    VStack(spacing: 10) {
                        ZStack {
                            RoundedRectangle(cornerRadius: 18)
                                .fill(scheme.accentColor)
                                .frame(width: 82, height: 82)
                            Circle()
                                .stroke(Color.white, lineWidth: 7)
                                .frame(width: 54, height: 54)
                            Image(systemName: "arrowtriangle.right.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(.white)
                        }
                        .shadow(color: Color.black.opacity(0.15), radius: 6, x: 0, y: 3)
                        .accessibilityHidden(true)

                        Text("Flowit")
                            .font(.system(size: 26, weight: .heavy, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.86))

                        Text("Native iOS Port • Version 1.0.0")
                            .font(.system(size: 14, weight: .semibold, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.6))

                        Text("194 built-in levels across Easy, Medium, Hard, and Community packs.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.55))
                            .multilineTextAlignment(.center)
                    }
                    .padding(18)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 18)
                            .fill(Color.white.opacity(0.88))
                    )

                    // Upstream attribution card
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Upstream Project")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.85))

                        InfoLine(label: "Project", value: "Flowit-Game/Flowit")
                        InfoLine(label: "Author", value: "ByteHamster and contributors")
                        InfoLine(label: "Upstream Commit", value: "7a190a0 (v4.4)")
                        InfoLine(label: "Upstream License", value: "GPL-3.0-only")
                        InfoLine(label: "Sounds", value: "click.wav, fill.wav, won.wav")
                        InfoLine(label: "Level Packs", value: "Easy 58 • Medium 54 • Hard 24 • Community 58")
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white.opacity(0.88))
                    )

                    // License card
                    VStack(alignment: .leading, spacing: 8) {
                        Text("GNU General Public License v3.0")
                            .font(.system(size: 16, weight: .heavy, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.85))
                        Text("This application is free software licensed under GPL-3.0-only. Full source code and full license text are bundled with the application.")
                            .font(.system(size: 13, weight: .medium, design: .rounded))
                            .foregroundColor(Color.black.opacity(0.65))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.white.opacity(0.88))
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 28)
            }
        }
    }
}

private struct InfoLine: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .foregroundColor(Color.black.opacity(0.55))
                .frame(width: 116, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundColor(Color.black.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
    }
}
