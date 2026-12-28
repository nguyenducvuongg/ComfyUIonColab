import ComfyColabCore
import SwiftUI

struct GPUConfigCard: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    @Binding var selectedConfig: GPUConfig
    let language: AppLanguage
    let isSessionBusy: Bool
    @Binding var isCheckingSessions: Bool
    let isStoppingExistingSession: Bool

    var body: some View {
        let gpuOptions: [GPUType] = [.t4, .l4, .a100, .h100]
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(
                        AppStrings.text(.gpuSectionTitle, language: language),
                        systemImage: "cpu.fill"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if orchestrator.existingSessions.isEmpty && !isSessionBusy {
                        FLXButton(variant: .outline) {
                            Task {
                                isCheckingSessions = true
                                await orchestrator.verifyNoActiveSessions()
                                isCheckingSessions = false
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if isCheckingSessions {
                                    FLXProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "magnifyingglass")
                                }
                                Text(AppStrings.text(.reattachCheckButton, language: language))
                            }
                        }
                        .controlSize(.small)
                        .disabled(isCheckingSessions || isStoppingExistingSession || orchestrator.isStoppingAllSessions)
                    }
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    ForEach(gpuOptions) { gpu in
                        let isSelected = selectedConfig.gpuType == gpu
                        let estRate = gpu.estimatedComputeUnitsPerHour(highMem: selectedConfig.highMem)
                        Button {
                            selectedConfig.gpuType = gpu
                            if !gpu.supportsHighMem {
                                selectedConfig.highMem = false
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(gpu.rawValue)
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                                    Spacer()
                                    FLXBadge(gpu.vramSpecBadge, variant: isSelected ? .primary : .secondary)
                                        .monospacedDigit()
                                }

                                Text(gpu.tierSubtitle(language: language))
                                    .font(.system(size: 11))
                                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.leading)

                                Text(String(format: "~%.2f CU/h", estRate))
                                    .font(.system(size: 10, weight: .medium).monospacedDigit())
                                    .foregroundStyle(isSelected ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textTertiary)
                            }
                            .padding(11)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                isSelected
                                    ? LiquidGlassPalette.cyanAccent.opacity(0.08)
                                    : Color.white.opacity(0.03),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(
                                        isSelected
                                            ? LiquidGlassPalette.cyanAccent.opacity(0.65)
                                            : LiquidGlassPalette.borderSubtle,
                                        lineWidth: isSelected ? 1.5 : 1
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(isSessionBusy)
                    }
                }

                FLXToggle(
                    AppStrings.text(.highMemToggle, language: language),
                    isOn: $selectedConfig.highMem
                )
                .disabled(isSessionBusy || !selectedConfig.gpuType.supportsHighMem)

                if !selectedConfig.gpuType.supportsHighMem {
                    Text(AppStrings.text(.highMemUnsupportedHint, language: language))
                        .font(.system(size: 11))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }
}
