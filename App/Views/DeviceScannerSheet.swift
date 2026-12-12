import SwiftUI
import CoreBluetooth
import BudsCore

struct DeviceScannerSheet: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.dismiss) private var dismiss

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

                // Bluetooth Status
                if viewModel.bluetoothState != .poweredOn && viewModel.bluetoothState != .unknown {
                    Section {
                        Label(bluetoothStatusMessage, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                // Discovered peripherals
                Section {
                    if viewModel.discoveredPeripherals.isEmpty {
                        HStack(spacing: 12) {
                            if viewModel.isScanning {
                                ProgressView()
                            } else {
                                Image(systemName: "magnifyingglass")
                                    .foregroundStyle(.secondary)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(viewModel.isScanning ? "Поиск Realme Buds Air 6 Pro…" : "Устройства не найдены")
                                    .font(.subheadline.weight(.medium))
                                Text("Откройте крышку кейса рядом с iPhone или подключите наушники в Настройках Bluetooth.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    } else {
                        ForEach(viewModel.discoveredPeripherals) { item in
                            Button {
                                viewModel.connect(to: item)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: item.isLikelyAir6Pro ? "earbuds" : "dot.radiowaves.left.and.right")
                                        .font(.title3)
                                        .foregroundStyle(item.isLikelyAir6Pro ? Color.blue : Color.secondary)
                                        .frame(width: 28)

                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name)
                                            .font(.body.weight(item.isLikelyAir6Pro ? .semibold : .regular))
                                            .foregroundStyle(.primary)
                                        HStack(spacing: 6) {
                                            if item.isLikelyAir6Pro {
                                                Text("Air 6 Pro")
                                                    .font(.caption2.weight(.semibold))
                                                    .foregroundStyle(.blue)
                                            }
                                            if item.isSystemConnected {
                                                Text("Подключены в iOS")
                                                    .font(.caption2)
                                                    .foregroundStyle(.green)
                                            }
                                            if item.advertisesOpoService {
                                                Text("OPOv1")
                                                    .font(.caption2.monospaced())
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }

                                    Spacer()

                                    signalBadge(rssi: item.rssi)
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
                    Text("Приложение ищет Realme Buds Air 6 Pro сразу двумя способами: среди уже подключённых в iOS Bluetooth и через прямое BLE-сканирование сервиса 079A.")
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
                            viewModel.state.connectionStatus == .preview ? "Выключить демо-режим" : "Открыть демо-режим без наушников",
                            systemImage: "sparkles"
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
                if viewModel.bluetoothState == .poweredOn {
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
        case .unauthorized: return "Нет разрешения на Bluetooth. Разрешите доступ в Настройках → Air 6 Pro."
        case .unsupported: return "Bluetooth LE не поддерживается на этом устройстве."
        default: return "Инициализация Bluetooth…"
        }
    }

    private func signalBadge(rssi: Int) -> some View {
        let symbol: String
        let color: Color
        if rssi >= -60 {
            symbol = "cellularbars"
            color = .green
        } else if rssi >= -78 {
            symbol = "cellularbars"
            color = .orange
        } else {
            symbol = "cellularbars"
            color = .secondary
        }
        return HStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.caption)
                .foregroundStyle(color)
            Text("\(rssi)")
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.secondary)
        }
    }
}
