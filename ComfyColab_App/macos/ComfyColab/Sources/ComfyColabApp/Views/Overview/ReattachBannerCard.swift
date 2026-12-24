import ComfyColabCore
import SwiftUI

struct ReattachBannerCard: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    let language: AppLanguage
    @Binding var isCheckingSessions: Bool
    let isStoppingExistingSession: Bool
    let onConfirmStopAll: () -> Void

    var body: some View {
        let activeAssignmentsCount = orchestrator.computeUsage?.activeAssignments ?? 0
        let anyKillInFlight = isStoppingExistingSession || orchestrator.isStoppingAllSessions

        FLXCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(
                            AppStrings.text(.reattachBannerTitle, language: language),
                            systemImage: "link.circle.fill"
                        )
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Text(AppStrings.text(.reattachBannerSubtitle, language: language))
                            .flxFont(.footnote)
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                    }

                    Spacer()

                    FLXButton(variant: .outline) {
                        Task {
                            isCheckingSessions = true
                            await orchestrator.verifyNoActiveSessions()
                            isCheckingSessions = false
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .controlSize(.small)
                    .disabled(isCheckingSessions || anyKillInFlight)
                    .accessibilityLabel(AppStrings.text(.reattachCheckButton, language: language))

                    FLXButton(
                        AppStrings.text(.stopAllSessionsButton, language: language),
                        systemImage: "trash.circle.fill",
                        role: .destructive,
                        variant: .outline
                    ) {
                        onConfirmStopAll()
                    }
                    .controlSize(.small)
                    .disabled(anyKillInFlight || isCheckingSessions)
                }

                if orchestrator.existingSessions.isEmpty && activeAssignmentsCount > 0 {
                    UnlistedAssignmentsCallout(language: language)
                } else {
                    FLXItemGroup {
                        ForEach(orchestrator.existingSessions) { record in
                            RemoteSessionItemRow(
                                record: record,
                                language: language,
                                disableActions: anyKillInFlight || isCheckingSessions,
                                isStoppingThis: orchestrator.stoppingExistingSessionID == record.id,
                                onReattach: {
                                    Task { await orchestrator.reattachSession(record) }
                                },
                                onStop: {
                                    Task { await orchestrator.stopExistingSession(record) }
                                }
                            )
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 16))
    }
}
