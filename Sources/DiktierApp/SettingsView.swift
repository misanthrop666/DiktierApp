import SwiftUI

struct SettingsView: View {
    @ObservedObject var state: AppState

    var body: some View {
        TabView {
            GeneralTab(state: state)
                .tabItem { Label("Allgemein", systemImage: "gearshape") }

            FilterTab(state: state)
                .tabItem { Label("Füllwörter", systemImage: "text.badge.xmark") }

            AboutTab()
                .tabItem { Label("Info", systemImage: "info.circle") }
        }
        .frame(width: 460, height: 360)
    }
}

// MARK: - General

private struct GeneralTab: View {
    @ObservedObject var state: AppState

    var body: some View {
        Form {
            Section("Aufnahme") {
                LabeledContent("Hotkey") {
                    ShortcutRecorderRow(state: state)
                }
                LabeledContent("Auto-Stop") {
                    Picker("", selection: $state.silenceTimeout) {
                        Text("1 s").tag(1.0)
                        Text("2,5 s").tag(2.5)
                        Text("5 s").tag(5.0)
                        Text("Nie").tag(0.0)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(maxWidth: 180)
                }
            }

            Section("System") {
                Toggle("Beim Systemstart öffnen", isOn: $state.launchAtLogin)
            }

            Section("Transkription") {
                LabeledContent("Modell") {
                    Text("whisper-large-v3-turbo")
                        .foregroundStyle(.secondary)
                        .fontDesign(.monospaced)
                        .font(.caption)
                }
                LabeledContent("Backend") {
                    Text("Apple MLX (Neural Engine)")
                        .foregroundStyle(.secondary)
                }
                LabeledContent("Sprache") {
                    Text("Deutsch")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Ausgabe") {
                Toggle("Füllwörter automatisch entfernen", isOn: $state.fillerFilterEnabled)
            }
        }
        .formStyle(.grouped)
        .padding(.top, 8)
    }
}

// MARK: - Shortcut recorder row

private struct ShortcutRecorderRow: View {
    @ObservedObject var state: AppState

    private var modifiers: [String] {
        var m: [String] = []
        if state.hotkeyModifierFlags.contains(.control) { m.append("^") }
        if state.hotkeyModifierFlags.contains(.option)  { m.append("⌥") }
        if state.hotkeyModifierFlags.contains(.shift)   { m.append("⇧") }
        if state.hotkeyModifierFlags.contains(.command) { m.append("⌘") }
        return m
    }

    var body: some View {
        HStack(spacing: 8) {
            if state.isRecordingShortcut {
                Text("Taste drücken…")
                    .foregroundStyle(.secondary)
                    .frame(minWidth: 110, alignment: .leading)
                Button("Abbrechen") {
                    state.isRecordingShortcut = false
                }
                .controlSize(.small)
            } else {
                HStack(spacing: 3) {
                    ForEach(modifiers, id: \.self) { KeyBadge($0) }
                    KeyBadge(state.hotkeyDisplayKey)
                }
                Button("Ändern") {
                    state.isRecordingShortcut = true
                }
                .controlSize(.small)
            }
        }
        .animation(.easeInOut(duration: 0.15), value: state.isRecordingShortcut)
    }
}

// MARK: - Filter

private struct FilterTab: View {
    @ObservedObject var state: AppState

    private let defaultWords = [
        "ähm", "äh", "hmm", "hm", "öhm",
        "also", "ne", "nee", "genau", "eigentlich",
        "sozusagen", "quasi", "halt", "irgendwie",
        "eben", "ehrlich gesagt"
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Füllwörter-Filter aktiv", isOn: $state.fillerFilterEnabled)
                .padding(.horizontal)
                .padding(.top, 16)

            Text("Gefilterte Wörter")
                .font(.headline)
                .padding(.horizontal)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                    ForEach(defaultWords, id: \.self) { word in
                        Text(word)
                            .font(.system(.caption, design: .rounded))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(.quaternary, in: Capsule())
                            .foregroundStyle(state.fillerFilterEnabled ? .primary : .tertiary)
                    }
                }
                .padding(.horizontal)
            }

            Text("Liste kann im Quellcode (FillWordFilter.swift) angepasst werden.")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.horizontal)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - About

private struct AboutTab: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "waveform.and.mic")
                .font(.system(size: 56, weight: .medium))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(red: 0.35, green: 0.10, blue: 0.80),
                                 Color(red: 0.60, green: 0.15, blue: 0.90)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .padding(.top, 24)

            VStack(spacing: 4) {
                Text("DiktierApp")
                    .font(.title2)
                    .fontWeight(.bold)
                Text("Version 1.1")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Text("Lokale Diktat-App für macOS.\nKeine Cloud, keine Abo-Kosten.\nGebaut mit Swift + Apple MLX Whisper.")
                .multilineTextAlignment(.center)
                .font(.body)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - KeyBadge

struct KeyBadge: View {
    let label: String
    init(_ label: String) { self.label = label }

    var body: some View {
        Text(label)
            .font(.system(.caption, design: .monospaced, weight: .semibold))
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(.quaternary, lineWidth: 1)
            )
    }
}
