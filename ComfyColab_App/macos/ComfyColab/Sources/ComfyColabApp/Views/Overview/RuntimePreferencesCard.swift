import ComfyColabCore
import SwiftUI

struct RuntimePreferencesCard: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    let selectedGPU: GPUType
    let language: AppLanguage
    let isSessionBusy: Bool

    var body: some View {
        let inferredProfile = BootProfile.inferred(from: orchestrator.settings)
        let activeProfile = orchestrator.settings.bootProfile == .custom ? inferredProfile : orchestrator.settings.bootProfile
        let resolvedFlags = orchestrator.settings.vramPreset.resolvedComfyArgs(for: selectedGPU)
        let sageActive = orchestrator.settings.enableSageAttention && selectedGPU.supportsSageAttention

        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                Label(
                    AppStrings.text(.settingsAppSectionTitle, language: language),
                    systemImage: "slider.horizontal.3"
                )
                .flxFont(.headline, weight: .semibold)
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                FLXFieldLabel(AppStrings.text(.bootProfileLabel, language: language)) {
                    HStack(spacing: 6) {
                        ForEach(BootProfile.selectableCases) { profile in
                            FLXButton(
                                profile.title(language: language),
                                variant: activeProfile == profile ? .primary : .secondary
                            ) {
                                controller.persistSettings(profile.applying(to: orchestrator.settings))
                            }
                            .controlSize(.small)
                            .disabled(isSessionBusy)
                        }
                    }
                }

                FLXFieldLabel(AppStrings.text(.vramPresetLabel, language: language)) {
                    VStack(alignment: .leading, spacing: 6) {
                        Picker(
                            AppStrings.text(.vramPresetLabel, language: language),
                            selection: Binding(
                                get: { orchestrator.settings.vramPreset },
                                set: { nextPreset in
                                    var updated = orchestrator.settings
                                    updated.vramPreset = nextPreset
                                    controller.persistSettings(updated)
                                }
                            )
                        ) {
                            ForEach(VRAMOptimizationPreset.allCases) { preset in
                                Text(preset.title(language: language)).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .disabled(isSessionBusy)

                        HStack(spacing: 6) {
                            let flagPreview = resolvedFlags.isEmpty
                                ? AppStrings.text(.vramPresetManual, language: language)
                                : resolvedFlags.joined(separator: " ")
                            FLXBadge(flagPreview, variant: .secondary)
                                .monospaced()

                            if sageActive {
                                FLXBadge("+ SageAttention", variant: .secondary)
                            } else if !selectedGPU.supportsSageAttention {
                                Text(AppStrings.text(.sageAttentionUnsupportedHint, language: language))
                                    .font(.system(size: 10))
                                    .foregroundStyle(LiquidGlassPalette.textTertiary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }

                FLXFieldLabel(AppStrings.text(.openModeLabel, language: language)) {
                    Picker(
                        AppStrings.text(.openModeLabel, language: language),
                        selection: Binding(
                            get: { orchestrator.settings.openMode },
                            set: { newMode in
                                var updated = orchestrator.settings
                                updated.openMode = newMode
                                controller.persistSettings(updated)
                            }
                        )
                    ) {
                        Text(AppStrings.text(.settingsOpenModeExternal, language: language))
                            .tag(OpenMode.externalBrowser)
                        Text(AppStrings.text(.settingsOpenModeEmbedded, language: language))
                            .tag(OpenMode.embeddedWebView)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                FLXFieldLabel(AppStrings.text(.idleWatchdogLabel, language: language)) {
                    HStack(spacing: 6) {
                        ForEach([0, 10, 20, 30, 60], id: \.self) { preset in
                            let label = preset == 0
                                ? AppStrings.text(.idleWatchdogDisabled, language: language)
                                : "\(preset) \(AppStrings.text(.minutesUnit, language: language))"
                            FLXButton(
                                label,
                                variant: orchestrator.settings.idleStopMinutes == preset ? .primary : .secondary
                            ) {
                                var updated = orchestrator.settings
                                updated.idleStopMinutes = preset
                                controller.persistSettings(updated)
                            }
                            .controlSize(.small)
                            .monospacedDigit()
                        }
                    }
                }

                Divider()
                    .overlay(LiquidGlassPalette.borderSubtle)

                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(AppStrings.text(.sessionNameLabel, language: language)): \(orchestrator.settings.sessionName)")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                        Text("\(AppStrings.text(.settingsDriveDataPath, language: language)): \(orchestrator.settings.driveDataPath)")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.textTertiary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }

                    Spacer()

                    SettingsLink {
                        Label(
                            AppStrings.text(.menuBarSettingsButton, language: language),
                            systemImage: "gearshape"
                        )
                    }
                    .buttonStyle(FLXButtonStyle(variant: .outline))
                    .controlSize(.small)
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }
}
