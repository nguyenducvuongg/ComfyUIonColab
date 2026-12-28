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

    private var filteredEntries: [ColabOrchestrator.LogEntry] {
        let trimmedQuery = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return orchestrator.logEntries.filter { entry in
            guard matchesFilter(entry.text) else { return false }
            if !trimmedQuery.isEmpty,
               entry.text.range(of: trimmedQuery, options: [.caseInsensitive, .diacriticInsensitive]) == nil {
                return false
            }
            return true
        }
    }

    var body: some View {
        let entries = filteredEntries
        return VStack(spacing: 10) {
            toolbarHeader(entries: entries)
            logBodyContainer(entries: entries)
        }
        .preferredColorScheme(.dark)
    }

    private func toolbarHeader(entries: [ColabOrchestrator.LogEntry]) -> some View {
        FLXCard {
            VStack(spacing: FLXSpacing.sm) {
                HStack(spacing: 10) {
                    Label(
                        AppStrings.text(.logConsoleTitle, language: language),
                        systemImage: "terminal.fill"
                    )
                    .flxFont(compact ? .subheadline : .headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    FLXBadge("\(entries.count)", variant: .secondary)
                        .monospacedDigit()

                    Spacer()

                    LiquidGlassContainer(spacing: 8) {
                        HStack(spacing: 8) {
                            FLXToggle(AppStrings.text(.logConsoleAutoScroll, language: language), isOn: $autoScroll)
                                .controlSize(.small)

                            FLXButton(
                                AppStrings.text(didCopyRecently ? .logConsoleCopied : .logConsoleCopy, language: language),
                                systemImage: didCopyRecently ? "checkmark" : "doc.on.doc",
                                variant: .secondary
                            ) {
                                copyVisibleLogs(entries)
                            }
                            .controlSize(.small)
                            .disabled(entries.isEmpty)

                            FLXButton(
                                AppStrings.text(.logConsoleClear, language: language),
                                systemImage: "trash",
                                role: .destructive,
                                variant: .outline
                            ) {
                                orchestrator.clearLogs()
                            }
                            .controlSize(.small)
                            .disabled(orchestrator.logs.isEmpty)
                        }
                    }
                }

                HStack(spacing: 10) {
                    FLXTextFieldGroup(
                        AppStrings.text(.logConsoleSearchPlaceholder, language: language),
                        text: $searchQuery
                    ) {
                        FLXTextFieldGroupAddon {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 11))
                        }
                    } trailing: {
                        if !searchQuery.isEmpty {
                            FLXTextFieldGroupAddon {
                                Button {
                                    searchQuery = ""
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.system(size: 11))
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel(AppStrings.text(.logConsoleClear, language: language))
                            }
                        }
                    }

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
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 12, spacing: 10))
    }

    private func logBodyContainer(entries: [ColabOrchestrator.LogEntry]) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(LiquidGlassPalette.consoleBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                )

            if entries.isEmpty {
                FLXEmpty {
                    FLXEmptyHeader {
                        FLXEmptyMedia(variant: .icon) {
                            Image(systemName: "terminal")
                        }
                        FLXEmptyDescription(AppStrings.text(.logConsoleEmpty, language: language))
                    }
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 3) {
                            ForEach(entries) { entry in
                                Text(entry.text)
                                    .font(.system(size: 11.5, design: .monospaced))
                                    .foregroundStyle(colorForLogLine(entry.text))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .textSelection(.enabled)
                                    .id(entry.id)
                            }

                            Color.clear
                                .frame(height: 1)
                                .id("log-console-bottom")
                        }
                        .padding(12)
                    }
                    .onChange(of: orchestrator.logEntries.last?.id) { _, _ in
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

    private func isTransientTunnelRefusal(_ lowercasedLine: String) -> Bool {
        lowercasedLine.contains("open failed: connect failed: connection refused")
    }

    private func matchesFilter(_ line: String) -> Bool {
        switch filterLevel {
        case .all:
            return true
        case .stages:
            return line.contains("[COMFYCOLAB_STAGE:") || line.contains("[ColabOrchestrator]")
        case .errors:
            let lower = line.lowercased()
            if isTransientTunnelRefusal(lower) {
                return false
            }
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
        if isTransientTunnelRefusal(lower) {
            return LiquidGlassPalette.amberAccent
        }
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

    private func copyVisibleLogs(_ entries: [ColabOrchestrator.LogEntry]) {
        let payload = entries.map(\.text).joined(separator: "\n")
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
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
