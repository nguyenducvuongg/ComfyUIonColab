import AppKit
import ComfyColabCore
import SwiftUI

private enum LogFilterLevel: String, CaseIterable, Identifiable {
    case all
    case stages
    case errors

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch self {
        case .all:
            return AppStrings.text(.logConsoleLevelAll, language: language)
        case .stages:
            return AppStrings.text(.logConsoleLevelStages, language: language)
        case .errors:
            return AppStrings.text(.logConsoleLevelErrors, language: language)
        }
    }
}

struct LogConsoleView: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    var compact: Bool = false

    @State private var searchQuery: String = ""
    @State private var filterLevel: LogFilterLevel = .all
    @State private var autoScroll: Bool = true
    @State private var didCopyRecently: Bool = false

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    private var filteredEntries: [(offset: Int, line: String)] {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return orchestrator.logs.enumerated().compactMap { offset, line in
            guard matchesFilter(line) else { return nil }
            if !trimmedQuery.isEmpty,
               line.range(of: trimmedQuery, options: [.caseInsensitive, .diacriticInsensitive]) == nil {
                return nil
            }
            return (offset, line)
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            toolbarHeader
            logBodyContainer
        }
        .preferredColorScheme(.dark)
    }

    private var toolbarHeader: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Label(
                    AppStrings.text(.logConsoleTitle, language: language),
                    systemImage: "terminal.fill"
                )
                .font(.system(size: compact ? 13 : 15, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text("\(filteredEntries.count)")
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .liquidGlassPill(tint: LiquidGlassPalette.indigoAccent)

                Spacer()

                LiquidGlassContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        Toggle(isOn: $autoScroll) {
                            Text(AppStrings.text(.logConsoleAutoScroll, language: language))
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }
                        .toggleStyle(.checkbox)

                        Button {
                            copyVisibleLogs()
                        } label: {
                            Label(
                                AppStrings.text(didCopyRecently ? .logConsoleCopied : .logConsoleCopy, language: language),
                                systemImage: didCopyRecently ? "checkmark" : "doc.on.doc"
                            )
                        }
                        .liquidGlassButton(
                            prominent: false,
                            tint: didCopyRecently ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.cyanAccent
                        )
                        .disabled(filteredEntries.isEmpty)

                        Button {
                            orchestrator.clearLogs()
                        } label: {
                            Label(
                                AppStrings.text(.logConsoleClear, language: language),
                                systemImage: "trash"
                            )
                        }
                        .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                        .disabled(orchestrator.logs.isEmpty)
                    }
                }
            }

            HStack(spacing: 10) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 11))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                    TextField(
                        AppStrings.text(.logConsoleSearchPlaceholder, language: language),
                        text: $searchQuery
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    if !searchQuery.isEmpty {
                        Button {
                            searchQuery = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(LiquidGlassPalette.textTertiary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(AppStrings.text(.logConsoleClear, language: language))
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
                .background(
                    LiquidGlassPalette.consoleBackground,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                )

                Picker(AppStrings.text(.logConsoleTitle, language: language), selection: $filterLevel) {
                    ForEach(LogFilterLevel.allCases) { level in
                        Text(level.title(language: language)).tag(level)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 240)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .elevatedCard(cornerRadius: 14)
    }

    private var logBodyContainer: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LiquidGlassPalette.consoleBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                )

            if filteredEntries.isEmpty {
                Text(AppStrings.text(.logConsoleEmpty, language: language))
                    .font(.system(size: 12.5, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textTertiary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 3) {
                            ForEach(filteredEntries, id: \.offset) { entry in
                                Text(entry.line)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(colorForLogLine(entry.line))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                                    .id(entry.offset)
                            }

                            Color.clear
                                .frame(height: 1)
                                .id("log-console-bottom")
                        }
                        .padding(12)
                    }
                    .onChange(of: orchestrator.logs) { _, _ in
                        guard autoScroll else { return }
                        proxy.scrollTo("log-console-bottom", anchor: .bottom)
                    }
                    .onAppear {
                        if autoScroll {
                            proxy.scrollTo("log-console-bottom", anchor: .bottom)
                        }
                    }
                }
            }
        }
    }

    private func matchesFilter(_ line: String) -> Bool {
        switch filterLevel {
        case .all:
            return true
        case .stages:
            return line.contains("[COMFYCOLAB_STAGE:") || line.contains("[ColabOrchestrator]")
        case .errors:
            let lower = line.lowercased()
            return lower.contains("error")
                || lower.contains("failed")
                || lower.contains("warning")
                || lower.contains("429")
                || lower.contains("503")
                || lower.contains("timeout")
        }
    }

    private func colorForLogLine(_ line: String) -> Color {
        let lower = line.lowercased()
        if lower.contains("error") || lower.contains("failed") || lower.contains("429") || lower.contains("503") {
            return LiquidGlassPalette.redAccent
        }
        if lower.contains("warning") || lower.contains("reconnect") {
            return LiquidGlassPalette.amberAccent
        }
        if line.contains("[COMFYCOLAB_STAGE:") {
            return LiquidGlassPalette.emeraldAccent
        }
        if line.contains("[ColabOrchestrator]") {
            return LiquidGlassPalette.cyanAccent
        }
        return Color.white.opacity(0.86)
    }

    private func copyVisibleLogs() {
        let payload = filteredEntries.map(\.line).joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(payload, forType: .string)
        didCopyRecently = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            didCopyRecently = false
        }
    }
}

#if DEBUG
#Preview("Log Console") {
    LogConsoleView(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    .frame(width: 820, height: 420)
    .padding()
    .background(LiquidGlassCanvasBackdrop(accentColor: LiquidGlassPalette.cyanAccent))
    .preferredColorScheme(.dark)
}
#endif
