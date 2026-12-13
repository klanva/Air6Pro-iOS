import SwiftUI
import CoreBluetooth
import BudsCore

struct DeviceScannerSheet: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.dismiss) private var dismiss

    private var visiblePeripherals: [DiscoveredPeripheralItem] {
        let filtered = viewModel.discoveredPeripherals.filter { $0.isLikelyAir6Pro || $0.advertisesOpoService }
        return filtered.isEmpty ? viewModel.discoveredPeripherals : filtered
    }

    var body: some View {
        NavigationStack {
            List {
                // Active session section
                if viewModel.state.connectionStatus == .connected || viewModel.state.connectionStatus == .preview {
                    Section("Текущая сессия") {
                        HStack(spacing: 12) {
                            Image("Air6ProHero")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 40, height: 40)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(viewModel.state.deviceName)
                                    .font(.headline)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.82)
                                Text(viewModel.state.connectionStatus.title)
                                    .font(.caption)
                                    .foregroundStyle(viewModel.state.connectionStatus == .connected ? .green : .blue)
                            }

                            Spacer()

                            Button("Отключить", role: .destructive) {
                                viewModel.disconnect()
                            }
                            .font(.caption.weight(.semibold))
                            .adaptiveGlassButton()
                        }
                    }
                }

                // Bluetooth Status (never display false warning when peripherals are present or in preview)
                if viewModel.state.connectionStatus != .preview,
                   visiblePeripherals.isEmpty,
                   viewModel.bluetoothState != .poweredOn && viewModel.bluetoothState != .unknown {
                    Section {
                        Label(bluetoothStatusMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                // Discovered peripherals
                Section {
                    if visiblePeripherals.isEmpty {
                        HStack(spacing: 12) {
                            if viewModel.isScanning {
                                ProgressView()
                            } else {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(.secondary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(viewModel.isScanning ? "Поиск Realme Buds Air 6 Pro…" : "Наушники не найдены")
                                    .font(.subheadline.weight(.medium))
                                Text("Откройте крышку кейса рядом с iPhone или подключите их в Настройках Bluetooth.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(visiblePeripherals) { item in
                            Button {
                                viewModel.connect(to: item)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "earbuds")
                                        .font(.title3)
                                        .foregroundStyle(item.isLikelyAir6Pro ? Color.accentColor : Color.secondary)
                                        .frame(width: 28)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.body.weight(item.isLikelyAir6Pro ? .semibold : .regular))
                                            .foregroundStyle(.primary)
                                        Text(item.isSystemConnected ? "Подключены в iOS" : "Рядом с iPhone")
                                            .font(.caption)
                                            .foregroundStyle(item.isSystemConnected ? .green : .secondary)
                                    }

                                    Spacer()

                                    signalIndicator(rssi: item.rssi)
                                }
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Устройства рядом")
                        Spacer()
                        if viewModel.isScanning {
                            ProgressView()
                                .controlSize(.small)
                        }
                    }
                } footer: {
                    Text("Откройте крышку кейса рядом с iPhone — наушники появятся в списке автоматически.")
                }

                Section {
                    Button {
                        if viewModel.isScanning {
                            viewModel.stopScan()
                        } else {
                            viewModel.startScan(autoConnect: false)
                        }
                    } label: {
                        Label(
                            viewModel.isScanning ? "Остановить поиск" : "Обновить поиск",
                            systemImage: viewModel.isScanning ? "stop.circle" : "arrow.clockwise"
                        )
                    }

                    Button {
                        viewModel.togglePreviewMode()
                        dismiss()
                    } label: {
                        Label(
                            viewModel.state.connectionStatus == .preview ? "Выключить демо-режим" : "Открыть демо-режим",
                            systemImage: "play.circle"
                        )
                    }
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Подключение")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
            .onAppear {
                if viewModel.state.connectionStatus != .preview, viewModel.bluetoothState == .poweredOn {
                    viewModel.startScan(autoConnect: false)
                }
            }
            .onDisappear {
                viewModel.stopScan()
            }
        }
    }

    private var bluetoothStatusMessage: String {
        switch viewModel.bluetoothState {
        case .poweredOff: return "Bluetooth выключен. Включите его в Пункте управления iPhone."
        case .unauthorized: return "Нет доступа к Bluetooth. Разрешите его в Настройках → Air 6 Pro."
        case .unsupported: return "Bluetooth недоступен на этом устройстве."
        default: return "Подготовка Bluetooth…"
        }
    }

    private func signalIndicator(rssi: Int) -> some View {
        let color: Color
        if rssi >= -60 {
            color = .green
        } else if rssi >= -78 {
            color = .orange
        } else {
            color = .secondary
        }
        return Image(systemName: "cellularbars")
            .font(.subheadline)
            .foregroundStyle(color)
            .accessibilityLabel("Уровень сигнала")
    }
}
