import SwiftUI
import ServiceManagement

struct SettingsOverlay: View {
    @ObservedObject var store: Store
    let quit: () -> Void
    @State private var loginItemOn = false

    var theme: Theme { store.theme }

    private var canManageLoginItem: Bool {
        Bundle.main.bundleIdentifier != nil && Bundle.main.bundlePath.hasSuffix(".app")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Settings")
                    .font(theme.labelFont)
                    .foregroundStyle(theme.textPrimary)
                Spacer()
                Button {
                    store.showSettings = false
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(theme.textSecondary)
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("SKIN · \(store.board.name.uppercased())")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(theme.textSecondary)
                HStack(spacing: 10) {
                    ForEach(ThemeID.allCases) { tid in
                        ThemeSwatch(
                            themeID: tid,
                            isSelected: store.board.themeID == tid.rawValue
                        ) {
                            store.board.themeID = tid.rawValue
                            Feedback.click(theme: Theme.theme(for: tid), doc: store.doc)
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("STALE AFTER  ·  \(staleLabel)")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(theme.textSecondary)
                Slider(value: $store.doc.staleHours, in: 0.5...24, step: 0.5)
                    .controlSize(.mini)
                    .frame(width: 220)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("CLICK SOUND")
                    .font(.system(size: 9, weight: .heavy, design: .rounded))
                    .tracking(1.5)
                    .foregroundStyle(theme.textSecondary)
                HStack(spacing: 5) {
                    soundChip("Skin", choice: "skin")
                    ForEach(SoundID.allCases) { sid in
                        soundChip(sid.displayName, choice: sid.rawValue)
                    }
                }
                HStack(spacing: 7) {
                    Image(systemName: "speaker.wave.1.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(theme.textSecondary)
                    Slider(value: $store.doc.soundVolume, in: 0...1)
                        .controlSize(.small)
                        .frame(width: 165)
                        .onChange(of: store.doc.soundVolume) { _, _ in
                            previewSound()
                        }
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.system(size: 9))
                        .foregroundStyle(theme.textSecondary)
                    Text("\(Int(store.doc.soundVolume * 100))%")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.textPrimary)
                        .frame(width: 30, alignment: .trailing)
                }
                HStack(spacing: 16) {
                    Toggle("Sound", isOn: $store.doc.soundOn)
                    Toggle("Haptics", isOn: $store.doc.hapticsOn)
                }
                .font(theme.smallFont)
                .foregroundStyle(theme.textPrimary)
                .toggleStyle(.checkbox)
                .controlSize(.small)
            }

            if canManageLoginItem {
                Toggle("Start at login", isOn: $loginItemOn)
                    .font(theme.smallFont)
                    .foregroundStyle(theme.textPrimary)
                    .toggleStyle(.checkbox)
                    .controlSize(.small)
                    .onAppear { loginItemOn = SMAppService.mainApp.status == .enabled }
                    .onChange(of: loginItemOn) { _, newValue in
                        do {
                            if newValue { try SMAppService.mainApp.register() }
                            else { try SMAppService.mainApp.unregister() }
                        } catch {
                            loginItemOn = SMAppService.mainApp.status == .enabled
                        }
                    }
            }

            Divider()

            HStack {
                Text("⌥⌘M toggles the board from anywhere")
                    .font(.system(size: 9, weight: .medium, design: .rounded))
                    .foregroundStyle(theme.textSecondary)
                Spacer()
                Button("Quit Waypoint", role: .destructive) { quit() }
                    .controlSize(.small)
            }
        }
        .padding(16)
        .frame(width: 290)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(theme.isDark ? Color.black.opacity(0.72) : Color.white.opacity(0.92))
                .shadow(color: .black.opacity(0.35), radius: 18, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(theme.isDark ? Color.white.opacity(0.15) : Color.black.opacity(0.12), lineWidth: 1)
        )
    }

    private var staleLabel: String {
        let h = store.doc.staleHours
        return h == floor(h) ? "\(Int(h))h" : String(format: "%.1fh", h)
    }

    private func soundChip(_ label: String, choice: String) -> some View {
        let selected = store.doc.soundChoice == choice
        return Button {
            store.doc.soundChoice = choice
            previewSound()
        } label: {
            Text(label)
                .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                .padding(.horizontal, 7)
                .padding(.vertical, 3.5)
                .background(Capsule().fill(selected ? theme.accent : Color.clear))
                .overlay(
                    Capsule().stroke(
                        selected ? theme.accent : theme.textSecondary.opacity(0.55),
                        lineWidth: 1
                    )
                )
                .foregroundStyle(selected ? (theme.isDark ? Color.black : Color.white) : theme.textPrimary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private func previewSound() {
        guard store.doc.soundOn else { return }
        SoundEngine.shared.play(
            Feedback.resolvedSound(theme: theme, doc: store.doc),
            volume: store.doc.soundVolume
        )
    }
}

private struct ThemeSwatch: View {
    let themeID: ThemeID
    let isSelected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        let t = Theme.theme(for: themeID)
        Button(action: action) {
            VStack(spacing: 3) {
                Circle()
                    .fill(
                        AngularGradient(
                            colors: Array(t.stageColors.prefix(4)),
                            center: .center
                        )
                    )
                    .overlay(
                        Circle().stroke(
                            isSelected ? Color.accentColor : Color.primary.opacity(0.25),
                            lineWidth: isSelected ? 2.5 : 1
                        )
                    )
                    .frame(width: 26, height: 26)
                    .scaleEffect(hovering ? 1.12 : 1)
                    .animation(.spring(response: 0.25, dampingFraction: 0.6), value: hovering)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(themeID.displayName)
        .onHover { hovering = $0 }
    }
}
