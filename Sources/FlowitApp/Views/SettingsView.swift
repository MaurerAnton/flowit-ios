// SPDX-License-Identifier: GPL-3.0-only
// Flowit iOS - Port of Flowit-Game/Flowit (GPL-3.0-only)

import FlowitCore
import SwiftUI

/// Port of `SettingsState.java` + additional useful controls (haptics, reset, about).
struct SettingsView: View {
    @EnvironmentObject private var app: AppViewModel
    @Environment(\.openURL) private var openURL
    @State private var showingResetConfirmation = false

    private static let levelEditorURL = URL(string: "https://flowit.bytehamster.com/")!

    private var scheme: FlowitColorScheme { app.colorScheme }

    var body: some View {
        VStack(spacing: 0) {
            FlowitTopBar(
                title: "SETTINGS",
                scheme: scheme,
                leadingTitle: "Back",
                leadingIdentifier: "settings_back_button",
                onLeading: { app.goBack() },
                trailingTitle: nil,
                trailingIdentifier: nil,
                onTrailing: nil
            )

            ScrollView {
                VStack(spacing: 16) {
                    // Sound toggle (volumeOn in upstream SettingsState)
                    SettingsToggleRow(
                        icon: app.store.isVolumeOn ? "speaker.wave.2.fill" : "speaker.slash.fill",
                        title: "Sound Effects",
                        subtitle: app.store.isVolumeOn ? "Click, fill, and win audio enabled" : "Audio muted",
                        isOn: app.store.isVolumeOn,
                        scheme: scheme,
                        identifier: "settings_sound_toggle",
                        action: { app.toggleVolume() }
                    )

                    // Haptics toggle (iOS native enhancement)
                    SettingsToggleRow(
                        icon: "iphone.radiowaves.left.and.right",
                        title: "Haptics",
                        subtitle: app.store.isHapticsOn ? "Subtle tactile feedback on taps" : "Haptics off",
                        isOn: app.store.isHapticsOn,
                        scheme: scheme,
                        identifier: "settings_haptics_toggle",
                        action: { app.toggleHaptics() }
                    )

                    // Color scheme / Colorblind toggle (colorschemeIndex in upstream SettingsState)
                    SettingsActionRow(
                        icon: "paintpalette.fill",
                        title: "Color Scheme",
                        subtitle: "\(scheme.name)\(scheme.isColorblind ? " (Colorblind-friendly)" : "")",
                        trailingBadge: "Switch",
                        scheme: scheme,
                        identifier: "settings_colorscheme_button",
                        action: { app.cycleColorScheme() }
                    )

                    // Color swatch preview strip
                    HStack(spacing: 10) {
                        ForEach([FlowColor.dark, .green, .blue, .orange, .red], id: \.self) { c in
                            VStack(spacing: 4) {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(scheme.fillColor(for: c))
                                    .frame(height: 28)
                                Text(c.rawValue.capitalized)
                                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                                    .foregroundColor(Color.black.opacity(0.55))
                            }
                        }
                    }
                    .padding(12)
                    .background(
                        RoundedRectangle(cornerRadius: 14)
                            .fill(Color.white.opacity(0.85))
                    )
                    .accessibilityIdentifier("settings_color_swatches")

                    // Tutorial button
                    SettingsActionRow(
                        icon: "questionmark.circle.fill",
                        title: "How to Play",
                        subtitle: "Review rules and special boxes",
                        trailingBadge: "Open",
                        scheme: scheme,
                        identifier: "settings_tutorial_button",
                        action: { app.openTutorial() }
                    )

                    // Level Editor link (matching upstream SettingsState editorButton -> flowit.bytehamster.com)
                    SettingsActionRow(
                        icon: "square.grid.3x3.topleft.filled",
                        title: "Level Editor",
                        subtitle: "Create custom levels at flowit.bytehamster.com",
                        trailingBadge: "Web",
                        scheme: scheme,
                        identifier: "settings_editor_button",
                        action: { openURL(Self.levelEditorURL) }
                    )

                    // Reset progress button
                    SettingsActionRow(
                        icon: "trash.fill",
                        title: "Reset Progress",
                        subtitle: "Clear all solved levels and best scores",
                        trailingBadge: "Reset",
                        destructive: true,
                        scheme: scheme,
                        identifier: "settings_reset_progress_button",
                        action: { showingResetConfirmation = true }
                    )

                    // About & License button
                    SettingsActionRow(
                        icon: "info.circle.fill",
                        title: "About & License",
                        subtitle: "Flowit v1.0.0 — GPL-3.0-only",
                        trailingBadge: "Info",
                        scheme: scheme,
                        identifier: "settings_about_button",
                        action: { app.openAbout() }
                    )
                }
                .padding(.horizontal, 20)
                .padding(.top, 20)
                .padding(.bottom, 28)
            }
        }
        .alert("Reset Progress?", isPresented: $showingResetConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button("Reset", role: .destructive) {
                app.resetAllProgress()
            }
        } message: {
            Text("This will clear all completed levels and best move counts. Settings will be preserved.")
        }
    }
}

private struct SettingsToggleRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let isOn: Bool
    let scheme: FlowitColorScheme
    let identifier: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(scheme.accentColor.opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(scheme.accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.84))
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.55))
                }

                Spacer()

                Text(isOn ? "ON" : "OFF")
                    .font(.system(size: 13, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(isOn ? scheme.greenColor : scheme.lockedTileColor)
                    )
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.88))
                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier(identifier)
        .accessibilityValue(isOn ? "ON" : "OFF")
    }
}

private struct SettingsActionRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let trailingBadge: String
    var destructive: Bool = false
    let scheme: FlowitColorScheme
    let identifier: String
    let action: () -> Void

    private var tint: Color {
        destructive ? scheme.redColor : scheme.accentColor
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(tint.opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: icon)
                        .font(.system(size: 19, weight: .bold))
                        .foregroundColor(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .foregroundColor(destructive ? scheme.redColor : Color.black.opacity(0.84))
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(Color.black.opacity(0.55))
                        .lineLimit(1)
                }

                Spacer()

                Text(trailingBadge)
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(tint)
                    )
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 16)
                    .fill(Color.white.opacity(0.88))
                    .shadow(color: Color.black.opacity(0.05), radius: 4, x: 0, y: 2)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier(identifier)
    }
}
