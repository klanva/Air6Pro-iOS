import SwiftUI
import UIKit
import BudsCore

struct BudsHomeView: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.sheetMorphNamespace) private var morphNamespace
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                // 1. Frameless Apple Settings -> AirPods Pro Hardware Hero (Zero neon glow or tint box)
                Section {
                    heroStage
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                        .listRowBackground(Color.clear)
                }

                if controlsEnabled {
                    // 2. Apple Batteries-Style Circular Battery Gauges (Left / Right / Case)
                    Section("Заряд") {
                        batteryRingsCard
                            .listRowInsets(EdgeInsets(top: 14, leading: 16, bottom: 14, trailing: 16))
                    }

                    // 3. Noise Control & 4-Level ANC Depth
                    Section("Управление шумом") {
                        VStack(alignment: .leading, spacing: 14) {
                            Picker("Управление шумом", selection: noiseModeBinding) {
                                Text("Шумодав").tag(NoiseMode.anc)
                                Text("Выкл").tag(NoiseMode.off)
                                Text("Прозрачно").tag(NoiseMode.transparency)
                            }
                            .pickerStyle(.segmented)

                            if state.noiseMode == .anc {
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 6) {
                                        Text("Глубина")
                                            .font(.footnote.weight(.medium))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text(state.ancLevel.subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                            .minimumScaleFactor(0.85)
                                    }

                                    Picker("Глубина шумоподавления", selection: ancLevelBinding) {
                                        ForEach(AncLevel.allCases) { level in
                                            Text(level.title).tag(level)
                                        }
                                    }
                                    .pickerStyle(.segmented)
                                }
                                .transition(.opacity.combined(with: .move(edge: .top)))
                            }
                        }
                        .padding(.vertical, 4)
                        .animation(reduceMotion ? nil : .snappy(duration: 0.28), value: state.noiseMode)
                    }

                    // 4. Two Connected Devices (Multipoint)
                    Section {
                        Toggle(isOn: multipointBinding) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Подключение к двум")
                                Text("Плавное переключение между устройствами")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }

                        if state.multipointEnabled {
                            if state.multipointDevices.isEmpty {
                                Text("Список устройств пуст")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            } else {
                                ForEach(state.multipointDevices) { device in
                                    multipointRow(device)
                                }
                            }
                        }
                    } header: {
                        HStack(spacing: 8) {
                            Text("Два устройства")
                            if state.multipointEnabled {
                                HStack(spacing: 3) {
                                    ForEach(0..<2, id: \.self) { slot in
                                        Circle()
                                            .fill(slot < state.connectedMultipointCount ? Color.green : Color(.tertiaryLabel))
                                            .frame(width: 6, height: 6)
                                    }
                                    Text("\(state.connectedMultipointCount)/2")
                                        .font(.caption2.monospacedDigit().weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .contentTransition(.numericText())
                                }
                                .textCase(nil)
                            }
                            Spacer()
                        }
                    } footer: {
                        if state.multipointEnabled && !state.multipointDevices.isEmpty {
                            Text("Нажмите кнопку справа, чтобы подключить или отключить второе устройство.")
                        }
                    }

                    // 5. Quick Actions
                    Section("Быстрые действия") {
                        GlassControlGroup(spacing: 10) {
                            HStack(spacing: 10) {
                                Button {
                                    viewModel.haptics.trigger(.tap)
                                    viewModel.isFindSheetPresented = true
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "dot.radiowaves.left.and.right")
                                        Text(state.isFindingBuds ? "Идёт сигнал…" : "Найти")
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(state.isFindingBuds ? Color.white : Color.accentColor)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity, minHeight: 28)
                                }
                                .tint(state.isFindingBuds ? .orange : .blue)
                                .adaptiveGlassButton(prominent: state.isFindingBuds)
                                .adaptiveZoomTransitionSource("find-sheet", in: morphNamespace)
                                .accessibilityIdentifier("buds.find")

                                Button {
                                    viewModel.toggleLiveActivity()
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: viewModel.liveActivityActive ? "checkmark.circle.fill" : "lock.rectangle.on.rectangle")
                                        Text(viewModel.liveActivityActive ? "На экране" : "Блокировка")
                                    }
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(viewModel.liveActivityActive ? Color.white : Color.accentColor)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .frame(maxWidth: .infinity, minHeight: 28)
                                }
                                .tint(viewModel.liveActivityActive ? .green : .blue)
                                .adaptiveGlassButton(prominent: viewModel.liveActivityActive)
                            }
                        }
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))

                        quickControlsGuideRow
                    }
                } else {
                    Section {
                        quickControlsGuideRow
                    } footer: {
                        Text("Откройте крышку кейса рядом с iPhone — наушники подключатся автоматически.")
                    }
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
                } else if !controlsEnabled {
                    viewModel.startScan(autoConnect: true)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.haptics.trigger(.tap)
                        viewModel.isSettingsPresented = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Настройки")
                    .accessibilityIdentifier("buds.settings")
                    .adaptiveZoomTransitionSource("settings-sheet", in: morphNamespace)
                }
            }
        }
    }

    // MARK: - Subviews

    private var quickControlsGuideRow: some View {
        Button {
            viewModel.haptics.trigger(.tap)
            viewModel.isQuickControlsGuidePresented = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "switch.2")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.tint)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Пункт управления и виджеты")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text("Шторка iOS, быстрые команды и виджеты")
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
    }

    private var heroStage: some View {
        let showClosedCase = !controlsEnabled || state.bothInCase

        return VStack(spacing: 12) {
            Image(showClosedCase ? "Air6ProCase" : "Air6ProHero")
                .resizable()
                .scaledToFit()
                .frame(height: showClosedCase ? 144 : 158)
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.38 : 0.10), radius: 14, y: 7)
                .animation(reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.82), value: showClosedCase)

            VStack(spacing: 4) {
                if controlsEnabled {
                    Text(state.wearSummaryText ?? "Realme Buds Air 6 Pro")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Не подключены")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                    Text("Откройте кейс рядом с iPhone")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            GlassControlGroup(spacing: 10) {
                if controlsEnabled {
                    Button {
                        viewModel.haptics.trigger(.tap)
                        viewModel.isScannerPresented = true
                    } label: {
                        HStack(spacing: 7) {
                            statusIndicatorDot
                            Text(state.connectionStatus.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                        }
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                    }
                    .buttonStyle(.plain)
                    .floatingGlassCapsule(tint: nil)
                    .adaptiveZoomTransitionSource("scanner-sheet", in: morphNamespace)
                    .accessibilityIdentifier("buds.scanner")
                } else {
                    HStack(spacing: 10) {
                        Button {
                            viewModel.haptics.trigger(.tap)
                            viewModel.isScannerPresented = true
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "dot.radiowaves.left.and.right")
                                Text("Подключить")
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 28)
                        }
                        .adaptiveGlassButton(prominent: true)
                        .adaptiveZoomTransitionSource("scanner-sheet", in: morphNamespace)
                        .accessibilityIdentifier("buds.scanner")

                        Button("Демо") {
                            viewModel.togglePreviewMode()
                        }
                        .font(.subheadline.weight(.semibold))
                        .adaptiveGlassButton()
                        .accessibilityIdentifier("buds.demo")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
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
        let isThisPhone = device.isConnected && device.displayName.lowercased().contains("iphone")

        return HStack(spacing: 12) {
            Image(systemName: device.symbolName)
                .font(.title3)
                .foregroundStyle(device.isConnected ? Color.accentColor : Color.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(device.displayName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 5) {
                    Circle()
                        .fill(device.isConnected ? Color.green : Color(.tertiaryLabel))
                        .frame(width: 6, height: 6)
                    Text(isThisPhone ? "Этот iPhone" : (device.isConnected ? "Подключено" : "В памяти"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer(minLength: 8)

            if !isThisPhone {
                Button(device.isConnected ? "Отключить" : "Подключить") {
                    viewModel.setMultipointDeviceConnected(device, connect: !device.isConnected)
                }
                .font(.caption.weight(.semibold))
                .tint(device.isConnected ? .secondary : .blue)
                .adaptiveGlassButton(prominent: !device.isConnected)
            }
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

                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(level != nil ? Color.primary : Color.secondary)
            }
            .frame(width: 62, height: 62)

            VStack(spacing: 1) {
                HStack(spacing: 3) {
                    Text(level.map { "\($0)%" } ?? "—")
                        .font(.system(.headline, design: .rounded).monospacedDigit().weight(.semibold))
                        .contentTransition(.numericText())
                        .foregroundStyle(level != nil ? Color.primary : Color.secondary)
                    if isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.green)
                    }
                }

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
