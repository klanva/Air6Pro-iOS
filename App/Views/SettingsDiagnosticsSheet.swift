import SwiftUI
import BudsCore
#if canImport(UIKit)
import UIKit
#endif

struct SettingsDiagnosticsSheet: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var copiedFeedback = false

    private var wireProfileBinding: Binding<OpoAncWireProfile> {
        Binding(
            get: { OpoAncWireProfile(rawValue: viewModel.prefs.preferredAncWireProfileRaw) ?? .auto },
            set: { viewModel.prefs.preferredAncWireProfileRaw = $0.rawValue }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. Hardware Info
                Section("Устройство") {
                    LabeledContent("Модель", value: "Realme Buds Air 6 Pro")
                    LabeledContent("Статус", value: viewModel.state.connectionStatus.title)
                    LabeledContent("Прошивка", value: viewModel.state.firmwareVersion ?? "—")
                    LabeledContent("Протокол", value: "OPOv1 BLE (079A)")
                }

                // 2. Live Activity & Preview
                Section("Система и экран блокировки") {
                    Toggle("Авто-запуск Живого виджета", isOn: $viewModel.prefs.autoLiveActivity)
                        .onChange(of: viewModel.prefs.autoLiveActivity) { _, enabled in
                            viewModel.haptics.trigger(enabled ? .toggleOn : .toggleOff)
                        }

                    Button {
                        viewModel.togglePreviewMode()
                    } label: {
                        Label(
                            viewModel.state.connectionStatus == .preview ? "Выйти из демо-режима" : "Включить демо-режим",
                            systemImage: "sparkles"
                        )
                    }
                }

                // 3. Tactile Haptics (No manual glass transparency slider — 100% synced with iOS!)
                Section {
                    Toggle("Тактильный отклик", isOn: $viewModel.prefs.hapticsEnabled)
                        .onChange(of: viewModel.prefs.hapticsEnabled) { _, on in
                            if on { viewModel.haptics.trigger(.toggleOn) }
                        }

                    if viewModel.prefs.hapticsEnabled {
                        Picker("Характер отклика", selection: $viewModel.prefs.hapticsProfile) {
                            ForEach(BudsHapticsProfile.allCases) { profile in
                                Text(profile.title).tag(profile)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: viewModel.prefs.hapticsProfile) { _, _ in
                            viewModel.haptics.trigger(.ancSwitch)
                        }

                        if viewModel.prefs.hapticsProfile != .system {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text("Интенсивность Taptic Engine")
                                        .font(.subheadline)
                                    Spacer()
                                    Text("\(Int((viewModel.prefs.hapticsIntensity * 100).rounded()))%")
                                        .font(.subheadline.monospacedDigit())
                                        .foregroundStyle(.secondary)
                                }

                                AdaptiveTickSlider(
                                    title: "Интенсивность",
                                    value: $viewModel.prefs.hapticsIntensity,
                                    in: 0.30...1.0,
                                    step: 0.10,
                                    ticks: [0.30, 0.50, 0.70, 0.85, 1.0],
                                    minIcon: "waveform.path.ecg",
                                    maxIcon: "bolt.fill",
                                    onTickChange: { viewModel.haptics.trigger(.sliderDetent) }
                                )
                            }
                            .padding(.vertical, 4)
                        }
                    }
                } header: {
                    Text("Тактильный отклик")
                } footer: {
                    Text("Прозрачность и контрастность Liquid Glass автоматически следуют системным настройкам iOS (Универсальный доступ → Дисплей).")
                }

                // 4. BLE Protocol Diagnostics
                Section {
                    Picker("Коды шумоподавления", selection: wireProfileBinding) {
                        ForEach(OpoAncWireProfile.allCases) { profile in
                            Text(profile.title).tag(profile)
                        }
                    }

                    Button {
                        copyReport()
                    } label: {
                        Label(
                            copiedFeedback ? "Отчёт скопирован" : "Скопировать диагностику BLE",
                            systemImage: copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc"
                        )
                    }

                    ShareLink(item: viewModel.buildDiagnosticsReport()) {
                        Label("Поделиться логом GATT / TX / RX", systemImage: "square.and.arrow.up")
                    }
                } header: {
                    Text("Диагностика протокола OPOv1")
                } footer: {
                    Text("Режим «Авто» использует расширенные коды Air 6 Pro (4/8/16/32). Если прошивка по BLE ждёт компактные коды (1/2/4), переключите профиль здесь.")
                }

                // 5. Recent Live Hex Log
                Section("Живой лог BLE (\(viewModel.logs.count))") {
                    if viewModel.logs.isEmpty {
                        Text("Пакетов пока нет. Подключите наушники для просмотра обмена TX/RX.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.logs.suffix(25).reversed()) { entry in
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
