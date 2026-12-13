import SwiftUI
import BudsCore
#if canImport(UIKit)
import UIKit
#endif

struct SettingsDiagnosticsSheet: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var copiedFeedback = false
    @State private var showDeveloperTools = false

    private var wireProfileBinding: Binding<OpoAncWireProfile> {
        Binding(
            get: { OpoAncWireProfile(rawValue: viewModel.prefs.preferredAncWireProfileRaw) ?? .auto },
            set: { viewModel.prefs.preferredAncWireProfileRaw = $0.rawValue }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. Clean Device Info
                Section("Устройство") {
                    LabeledContent("Модель", value: "Realme Buds Air 6 Pro")
                    LabeledContent("Статус", value: viewModel.state.connectionStatus.title)
                    if viewModel.state.connectionStatus.isInteractive,
                       let fw = viewModel.state.firmwareVersion {
                        LabeledContent("Версия прошивки", value: fw)
                    }
                }

                // 2. Notifications & Lock Screen
                Section {
                    Toggle(isOn: $viewModel.prefs.notifyBatteryAlerts) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Уведомления о заряде")
                            Text("Низкий заряд (≤ 20%) и полная зарядка кейса")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.prefs.notifyBatteryAlerts) { _, enabled in
                        viewModel.haptics.trigger(enabled ? .toggleOn : .toggleOff)
                        if enabled {
                            Task { await viewModel.notifications.requestAuthorizationIfNeeded() }
                        }
                    }

                    Toggle(isOn: $viewModel.prefs.autoLiveActivity) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Авто-запуск на экране блокировки")
                            Text("Показывать заряд и шумодав при подключении")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .onChange(of: viewModel.prefs.autoLiveActivity) { _, enabled in
                        viewModel.haptics.trigger(enabled ? .toggleOn : .toggleOff)
                    }
                } header: {
                    Text("Уведомления и экран блокировки")
                }

                // 3. Clean Haptics Toggle (Zero over-engineered sliders)
                Section("Отклик") {
                    Toggle("Тактильный отклик", isOn: $viewModel.prefs.hapticsEnabled)
                        .onChange(of: viewModel.prefs.hapticsEnabled) { _, on in
                            if on { viewModel.haptics.trigger(.toggleOn) }
                        }
                }

                // 4. Developer & BLE Diagnostics tucked cleanly away
                Section {
                    DisclosureGroup("Диагностика и демо-режим", isExpanded: $showDeveloperTools) {
                        Button {
                            viewModel.togglePreviewMode()
                        } label: {
                            Label(
                                viewModel.state.connectionStatus == .preview ? "Выключить демо-режим" : "Включить демо-режим",
                                systemImage: "play.circle"
                            )
                        }

                        Picker("Профиль команд ANC", selection: wireProfileBinding) {
                            ForEach(OpoAncWireProfile.allCases) { profile in
                                Text(profile.title).tag(profile)
                            }
                        }

                        Button {
                            copyReport()
                        } label: {
                            Label(
                                copiedFeedback ? "Отчёт скопирован" : "Скопировать диагностику",
                                systemImage: copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                        }

                        ShareLink(item: viewModel.buildDiagnosticsReport()) {
                            Label("Поделиться логом BLE", systemImage: "square.and.arrow.up")
                        }

                        if !viewModel.logs.isEmpty {
                            ForEach(viewModel.logs.suffix(12).reversed()) { entry in
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(entry.direction)
                                            .font(.caption2.monospaced().weight(.bold))
                                            .foregroundStyle(directionColor(entry.direction))
                                        Spacer()
                                        Text(entry.timestamp, style: .time)
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    Text(entry.message)
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.primary)
                                        .textSelection(.enabled)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Настройки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func copyReport() {
#if canImport(UIKit)
        UIPasteboard.general.string = viewModel.buildDiagnosticsReport()
#endif
        viewModel.haptics.trigger(.copySuccess)
        copiedFeedback = true
        Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            copiedFeedback = false
        }
    }

    private func directionColor(_ dir: String) -> Color {
        switch dir {
        case "TX": return .blue
        case "RX": return .green
        case "ERR": return .red
        case "WARN": return .orange
        default: return .secondary
        }
    }
}
