import SwiftUI
import UIKit
import BudsCore

struct BudsHomeView: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.sheetMorphNamespace) private var morphNamespace
    @Environment(\.colorScheme) private var colorScheme

    private var state: Air6ProState { viewModel.state }
    private var controlsEnabled: Bool { state.connectionStatus.isInteractive }

    private var noiseModeBinding: Binding<NoiseMode> {
        Binding(
            get: { viewModel.state.noiseMode },
            set: { newMode in
                if newMode != viewModel.state.noiseMode {
                    viewModel.setNoiseMode(newMode)
                }
            }
        )
    }

    private var ancLevelBinding: Binding<AncLevel> {
        Binding(
            get: { viewModel.state.ancLevel },
            set: { newLevel in
                if newLevel != viewModel.state.ancLevel {
                    viewModel.setAncLevel(newLevel)
                }
            }
        )
    }

    private var multipointBinding: Binding<Bool> {
        Binding(
            get: { viewModel.state.multipointEnabled },
            set: { viewModel.setMultipointEnabled($0) }
        )
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. AirPods-Style Product Stage & Connection Pill
                Section {
                    heroStage
                        .listRowInsets(EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16))
                }

                // 2. Apple Batteries-Style Circular Battery Gauges (Left / Right / Case)
                Section {
                    batteryRingsCard
                        .listRowInsets(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                } header: {
                    Text("Заряд аккумулятора")
                }

                // 3. Noise Control & Air 6 Pro 4-Level ANC Depth (Native Draggable Liquid Glass Lenses)
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        Picker("Управление шумом", selection: noiseModeBinding) {
                            Text("Шумодав").tag(NoiseMode.anc)
                            Text("Выкл").tag(NoiseMode.off)
                            Text("Прозрачн.").tag(NoiseMode.transparency)
                        }
                        .pickerStyle(.segmented)
                        .disabled(!controlsEnabled)

                        if state.noiseMode == .anc {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    Text("Глубина шумоподавления")
                                        .font(.footnote.weight(.medium))
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(state.ancLevel.title)
                                        .font(.footnote.weight(.semibold))
                                        .foregroundStyle(.tint)
                                }

                                Picker("Глубина шумоподавления", selection: ancLevelBinding) {
                                    ForEach(AncLevel.allCases) { level in
                                        Text(level.title).tag(level)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .disabled(!controlsEnabled)

                                Text(state.ancLevel.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .padding(.vertical, 4)
                    .animation(.snappy(duration: 0.28), value: state.noiseMode)
                } header: {
                    Text("Управление шумом")
                } footer: {
                    if !controlsEnabled {
                        Text("Подключите Realme Buds Air 6 Pro или включите демо-режим выше, чтобы управлять шумоподавлением.")
                    }
                }

                // 4. Two Connected Devices (Multipoint)
                Section {
                    Toggle(isOn: multipointBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Два устройства")
                                Text("Одновременное подключение к iPhone и ПК/Mac")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "laptopcomputer.and.iphone")
                                .foregroundStyle(.blue)
                        }
                    }
                    .disabled(!controlsEnabled)

                    if state.multipointEnabled {
                        if state.multipointDevices.isEmpty {
                            HStack(spacing: 10) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                    .foregroundStyle(.secondary)
                                Text(controlsEnabled ? "Список сопряжённых устройств пуст" : "Устройства появятся после подключения")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if controlsEnabled {
                                    Button {
                                        viewModel.refreshMultipointDevices()
                                    } label: {
                                        Image(systemName: "arrow.clockwise")
                                    }
                                    .adaptiveGlassButton()
                                }
                            }
                        } else {
                            ForEach(state.multipointDevices) { device in
                                multipointRow(device)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Подключённые устройства")
                        Spacer()
                        if controlsEnabled && state.multipointEnabled {
                            Button("Обновить") {
                                viewModel.refreshMultipointDevices()
                            }
                            .font(.caption.weight(.medium))
                            .textCase(nil)
                        }
                    }
                } footer: {
                    if state.multipointEnabled && !state.multipointDevices.isEmpty {
                        Text("Активно: \(state.connectedMultipointCount) из 2 слотов. Нажмите кнопку справа, чтобы подключить или отключить второе устройство.")
                    }
                }

                // 5. Quick System Actions (Find My Earbuds, Lock Screen Live Activity, Control Center & Back Tap Guide)
                Section {
                    GlassControlGroup(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                viewModel.haptics.trigger(.tap)
                                viewModel.isFindSheetPresented = true
                            } label: {
                                Label(
                                    state.isFindingBuds ? "Идёт сигнал…" : "Найти",
                                    systemImage: "dot.radiowaves.left.and.right"
                                )
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                                .frame(maxWidth: .infinity, minHeight: 28)
                            }
                            .tint(state.isFindingBuds ? .orange : .blue)
                            .adaptiveGlassButton(prominent: state.isFindingBuds)
                            .adaptiveZoomTransitionSource("find-sheet", in: morphNamespace)
                            .accessibilityIdentifier("buds.find")

                            Button {
                                viewModel.toggleLiveActivity()
                            } label: {
                                Label(
                                    viewModel.liveActivityActive ? "На экране" : "Живой виджет",
                                    systemImage: viewModel.liveActivityActive ? "checkmark.circle.fill" : "platter.filled.bottom.and.arrow.down.iphone"
                                )
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .minimumScaleFactor(0.82)
                                .frame(maxWidth: .infinity, minHeight: 28)
                            }
                            .tint(viewModel.liveActivityActive ? .green : .blue)
                            .adaptiveGlassButton(prominent: viewModel.liveActivityActive)
                        }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

                    Button {
                        viewModel.haptics.trigger(.tap)
                        viewModel.isQuickControlsGuidePresented = true
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "switch.2")
                                .font(.title3)
                                .foregroundStyle(.tint)
                                .frame(width: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Шторка iOS и касание корпуса")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text("Как вывести шумодав рядом с громкостью и на заднюю панель")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .adaptiveZoomTransitionSource("guide-sheet", in: morphNamespace)
                    .accessibilityIdentifier("buds.guide")
                } header: {
                    Text("Быстрые действия")
                }

                if let error = state.lastError {
                    Section {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.footnote)
                            .foregroundStyle(.orange)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Air 6 Pro")
            .navigationBarTitleDisplayMode(.large)
            .refreshable {
                if state.connectionStatus == .connected {
                    viewModel.requestFullState()
                } else {
                    viewModel.startScan(autoConnect: true)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if state.connectionStatus == .preview {
                        Button("Выйти из демо") {
                            viewModel.togglePreviewMode()
                        }
                        .font(.subheadline.weight(.medium))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.haptics.trigger(.tap)
                        viewModel.isSettingsPresented = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Настройки и диагностика")
                    .accessibilityIdentifier("buds.settings")
                    .adaptiveZoomTransitionSource("settings-sheet", in: morphNamespace)
                }
            }
        }
    }

    // MARK: - Subviews

    private var heroStage: some View {
        VStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                heroGlowColor.opacity(colorScheme == .dark ? 0.24 : 0.14),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 12,
                            endRadius: 110
                        )
                    )
                    .frame(width: 220, height: 170)

                Image(state.bothInCase ? "Air6ProCase" : "Air6ProHero")
                    .resizable()
                    .scaledToFit()
                    .frame(height: state.bothInCase ? 148 : 158)
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.14), radius: 16, y: 8)
                    .animation(.spring(response: 0.42, dampingFraction: 0.82), value: state.bothInCase)
            }

            VStack(spacing: 4) {
                Text(state.deviceName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)

                if let wearSummary = state.wearSummaryText, controlsEnabled {
                    Text(wearSummary)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if let fw = state.firmwareVersion, controlsEnabled {
                    Text("Прошивка \(fw)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                } else {
                    Text("Откройте кейс или подключите в Bluetooth")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            GlassControlGroup(spacing: 10) {
                HStack(spacing: 10) {
                    Button {
                        viewModel.haptics.trigger(.tap)
                        viewModel.isScannerPresented = true
                    } label: {
                        HStack(spacing: 7) {
                            statusIndicatorDot
                            Text(state.connectionStatus.title)
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .floatingGlassCapsule(tint: connectionPillTint)
                    .adaptiveZoomTransitionSource("scanner-sheet", in: morphNamespace)
                    .accessibilityIdentifier("buds.scanner")

                    if !controlsEnabled {
                        Button("Демо-режим") {
                            viewModel.togglePreviewMode()
                        }
                        .font(.subheadline.weight(.semibold))
                        .adaptiveGlassButton()
                        .accessibilityIdentifier("buds.demo")
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var statusIndicatorDot: some View {
        switch state.connectionStatus {
        case .scanning, .connecting, .handshaking:
            ProgressView()
                .controlSize(.mini)
        case .connected:
            Circle()
                .fill(Color.green)
                .frame(width: 8, height: 8)
        case .preview:
            Circle()
                .fill(Color.blue)
                .frame(width: 8, height: 8)
        case .disconnected:
            Circle()
                .fill(Color(.tertiaryLabel))
                .frame(width: 8, height: 8)
        }
    }

    private var heroGlowColor: Color {
        switch state.noiseMode {
        case .anc: return .blue
        case .transparency: return .mint
        case .off: return .gray
        }
    }

    private var connectionPillTint: Color? {
        switch state.connectionStatus {
        case .connected: return .green.opacity(0.18)
        case .preview: return .blue.opacity(0.18)
        default: return nil
        }
    }

    private var batteryRingsCard: some View {
        HStack(spacing: 12) {
            BatteryGaugeColumn(
                title: "Левый",
                symbol: "earbud.left",
                level: state.battery.left,
                isCharging: state.battery.leftCharging
            )
            BatteryGaugeColumn(
                title: "Правый",
                symbol: "earbud.right",
                level: state.battery.right,
                isCharging: state.battery.rightCharging
            )
            BatteryGaugeColumn(
                title: "Кейс",
                symbol: "earbuds.case",
                level: state.battery.caseLevel,
                isCharging: state.battery.caseCharging
            )
        }
        .frame(maxWidth: .infinity)
    }

    private func multipointRow(_ device: MultipointDevice) -> some View {
        HStack(spacing: 12) {
            Image(systemName: device.symbolName)
                .font(.title3)
                .foregroundStyle(device.isConnected ? Color.blue : Color.secondary)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(device.displayName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle()
                        .fill(device.isConnected ? Color.green : Color(.tertiaryLabel))
                        .frame(width: 6, height: 6)
                    Text(device.isConnected ? "Подключено" : "В памяти")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            Button(device.isConnected ? "Отключить" : "Подключить") {
                viewModel.setMultipointDeviceConnected(device, connect: !device.isConnected)
            }
            .font(.caption.weight(.semibold))
            .tint(device.isConnected ? .secondary : .blue)
            .adaptiveGlassButton(prominent: !device.isConnected)
            .disabled(!controlsEnabled)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Apple Batteries Circular Ring Component

struct BatteryGaugeColumn: View {
    let title: String
    let symbol: String
    let level: Int?
    let isCharging: Bool

    private var fraction: Double {
        guard let level else { return 0 }
        return min(1.0, max(0.0, Double(level) / 100.0))
    }

    private var ringColor: Color {
        guard let level else { return Color(.tertiaryLabel) }
        if isCharging { return .green }
        if level <= 20 { return .red }
        if level <= 35 { return .orange }
        return .green
    }

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.10), lineWidth: 6)

                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(
                        ringColor,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.spring(response: 0.45, dampingFraction: 0.85), value: level)

                VStack(spacing: 1) {
                    Image(systemName: symbol)
                        .font(.system(size: 16, weight: .semibold))
                        .imageScale(.medium)
                        .frame(width: 24, height: 22)
                        .foregroundStyle(level != nil ? Color.primary : Color.secondary)

                    if isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.green)
                    }
                }
            }
            .frame(width: 62, height: 62)

            VStack(spacing: 1) {
                Text(level.map { "\($0)%" } ?? "—")
                    .font(.system(.headline, design: .rounded).monospacedDigit().weight(.semibold))
                    .contentTransition(.numericText())
                    .foregroundStyle(level != nil ? Color.primary : Color.secondary)

                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title): \(level.map { "\($0) процентов" } ?? "нет данных")\(isCharging ? ", заряжается" : "")")
    }
}
