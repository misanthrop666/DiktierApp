import SwiftUI

struct PopoverContentView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            header
            if !state.accessibilityGranted {
                accessibilityBanner
            }
            Divider()
            statusRow
            if state.status == .recording && !state.interimTranscription.isEmpty {
                interimRow
            }
            if !state.lastTranscription.isEmpty || !state.history.isEmpty {
                Divider()
                transcriptionSection
            }
            Divider()
            footer
        }
        .frame(width: 340)
        .background(.ultraThinMaterial)
    }

    // MARK: - Accessibility Warning

    private var accessibilityBanner: some View {
        Button {
            // Registers app with TCC (adds it to Accessibility list) and opens System Settings
            let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
            AXIsProcessTrustedWithOptions(opts)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "hand.raised.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(.orange)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Eingabehilfen erforderlich")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                    Text("Hier tippen → Systemeinstellungen öffnen → DiktierApp aktivieren")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.orange.opacity(0.12))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "mic.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(state.status == .recording ? .red : .primary)
                .symbolEffect(.pulse, options: .speed(1.5).repeating, isActive: state.status == .recording)

            Text("DiktierApp")
                .font(.system(.subheadline, design: .rounded, weight: .semibold))

            Spacer()

            Group {
                if state.isRecordingShortcut {
                    Text("Taste drücken…")
                        .foregroundStyle(.orange)
                } else {
                    HStack(spacing: 3) {
                        if !state.hotkeyModifierDisplay.isEmpty {
                            Text(state.hotkeyModifierDisplay)
                        }
                        Text(state.hotkeyDisplayKey)
                    }
                }
            }
            .font(.caption2)
            .fontWeight(.medium)
            .foregroundStyle(state.isRecordingShortcut ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    // MARK: - Status

    private var interimRow: some View {
        Text(state.interimTranscription)
            .font(.caption)
            .foregroundStyle(.secondary)
            .italic()
            .lineLimit(4)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.red.opacity(0.05))
            .transition(.opacity)
    }

    private var statusRow: some View {
        HStack(spacing: 10) {
            statusDot

            Text(state.status.label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .animation(.easeInOut, value: state.status.label)

            Spacer()

            if state.status == .transcribing {
                ProgressView().controlSize(.small)
            } else if state.status == .recording {
                WaveformView()
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .animation(.easeInOut(duration: 0.25), value: state.status.label)
    }

    private var statusDot: some View {
        ZStack {
            // Pulsierender Ring während Aufnahme
            Circle()
                .stroke(state.status.color.opacity(0.35), lineWidth: 4)
                .frame(width: 16, height: 16)
                .scaleEffect(state.status == .recording ? 1.0 : 0.6)
                .opacity(state.status == .recording ? 1 : 0)
                .animation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true), value: state.status == .recording)

            Circle()
                .fill(state.status.color)
                .frame(width: 8, height: 8)
        }
        .frame(width: 18, height: 18)
    }

    // MARK: - Transkription + Verlauf

    @ViewBuilder
    private var transcriptionSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !state.lastTranscription.isEmpty {
                VStack(alignment: .leading, spacing: 5) {
                    Label("Letzte Transkription", systemImage: "doc.text")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundStyle(.tertiary)

                    Text(state.lastTranscription)
                        .font(.body)
                        .textSelection(.enabled)
                        .lineLimit(5)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            if !state.history.isEmpty {
                if !state.lastTranscription.isEmpty { Divider() }
                historyList
            }
        }
    }

    private var historyList: some View {
        VStack(alignment: .leading, spacing: 0) {
            Label("Verlauf", systemImage: "clock")
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.tertiary)
                .padding(.horizontal, 14)
                .padding(.top, 9)
                .padding(.bottom, 5)

            ForEach(state.history.prefix(5)) { entry in
                HStack(alignment: .top, spacing: 10) {
                    Text(entry.formattedTime)
                        .font(.caption2)
                        .foregroundStyle(.quaternary)
                        .frame(width: 38, alignment: .leading)
                        .padding(.top, 1)

                    Text(entry.text)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 3)
            }
        }
        .padding(.bottom, 8)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Toggle(isOn: $state.fillerFilterEnabled) {
                Text("Füllwörter filtern")
                    .font(.subheadline)
            }
            .toggleStyle(.switch)
            .controlSize(.mini)

            Spacer()

            SettingsLink {
                Text("Einstellungen")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)

            Text("·")
                .font(.subheadline)
                .foregroundStyle(.quaternary)

            Button("Beenden") { NSApp.terminate(nil) }
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}

// MARK: - Waveform-Animation

struct WaveformView: View {
    @State private var heights: [CGFloat] = [0.4, 0.7, 0.5, 0.9, 0.6, 0.3, 0.8]
    let ticker = Timer.publish(every: 0.11, on: .main, in: .common).autoconnect()

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(heights.enumerated()), id: \.offset) { _, h in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(.red.gradient)
                    .frame(width: 3, height: h * 18 + 3)
            }
        }
        .animation(.spring(duration: 0.11), value: heights)
        .onReceive(ticker) { _ in
            heights = (0..<7).map { _ in CGFloat.random(in: 0.15...1.0) }
        }
    }
}
