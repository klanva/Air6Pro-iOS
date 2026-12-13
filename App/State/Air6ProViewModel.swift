import Foundation
import CoreFoundation
import Observation
import CoreBluetooth
import WidgetKit
import BudsCore

public enum Air6ProTab: Hashable, Sendable {
    case home
    case audio
    case gestures
}

@Observable
@MainActor
public final class Air6ProViewModel {
    public static let shared = Air6ProViewModel()

    public var prefs: BudsPreferences
    public let haptics: HapticsManager
    public let liveActivity: BudsLiveActivityController
    public let notifications: BudsNotificationManager
    private let transport: OpoBLETransport
    private let sharedStore: Air6ProSharedStore
    private var proto = OpoProtocol()
    private var batteryAlertState = BudsBatteryAlertState()

    public var selectedTab: Air6ProTab = .home
    public var state: Air6ProState
    public var discoveredPeripherals: [DiscoveredPeripheralItem] = []
    public var bluetoothState: CBManagerState = .unknown
    public var logs: [BleLogEntry] = []
    public var findSecondsRemaining: Int = 0
    public var liveActivityActive: Bool = false

    // Modal presentation flags
    public var isScannerPresented: Bool = false
    public var isFindSheetPresented: Bool = false
    public var isSettingsPresented: Bool = false
    public var isQuickControlsGuidePresented: Bool = false

    private var findTimerTask: Task<Void, Never>?
    private var refreshTask: Task<Void, Never>?
    private var settleQueryTask: Task<Void, Never>?
    private var isStarted = false

    public init(
        prefs: BudsPreferences? = nil,
        sharedStore: Air6ProSharedStore = Air6ProSharedStore()
    ) {
        let resolvedPrefs = prefs ?? BudsPreferences()
        self.prefs = resolvedPrefs
        self.haptics = HapticsManager(prefs: resolvedPrefs)
        self.liveActivity = BudsLiveActivityController()
        self.notifications = BudsNotificationManager()
        self.transport = OpoBLETransport()
        self.sharedStore = sharedStore
        self.state = Air6ProState()
        self.liveActivityActive = liveActivity.isActive
        self.transport.delegate = self

        // Hydrate cached battery / noise mode from App Group snapshot for zero-blank launch
        if let cached = sharedStore.loadSnapshot() {
            state.battery = BatteryState(
                left: cached.leftBattery,
                right: cached.rightBattery,
                caseLevel: cached.caseBattery,
                leftCharging: cached.leftCharging,
                rightCharging: cached.rightCharging,
                caseCharging: cached.caseCharging
            )
            state.noiseMode = cached.noiseMode
            state.ancLevel = cached.ancLevel
            state.ancCycleMask = cached.ancCycleMask
            state.gameMode = cached.gameMode
            state.spatialAudio = cached.spatialAudio
            state.multipointEnabled = cached.multipointEnabled
            state.multipointDevices = cached.connectedDevices
            state.lastSyncedAt = cached.updatedAt
        }
    }

    public var effectiveAncWireProfile: OpoAncWireProfile {
        let preferred = OpoAncWireProfile(rawValue: prefs.preferredAncWireProfileRaw) ?? .auto
        if preferred == .auto {
            return state.detectedWireProfile
        }
        return preferred
    }

    public var discoveredGattSummary: [String] {
        transport.discoveredGattSummary
    }

    public var isScanning: Bool {
        transport.isScanning
    }

    // MARK: - Lifecycle

    public func startIfNeeded() {
        guard !isStarted else { return }
        isStarted = true
#if targetEnvironment(simulator)
        if let mode = ProcessInfo.processInfo.environment["AIR6PRO_PREVIEW"] {
            loadSimulatorPreview(mode: mode)
            return
        }
#endif
        registerDarwinCommandObserver()
        notifications.configure()
        let savedUUID = prefs.lastPeripheralUUID.flatMap(UUID.init(uuidString:))
        transport.start(preferredPeripheralUUID: savedUUID)
        consumePendingWidgetCommandsIfNeeded()
    }

#if targetEnvironment(simulator)
    private func loadSimulatorPreview(mode: String) {
        bluetoothState = .poweredOn
        discoveredPeripherals = [
            DiscoveredPeripheralItem(
                id: UUID(uuidString: "11111111-2222-3333-4444-555555555555")!,
                name: "Realme Buds Air 6 Pro",
                rssi: -48,
                isSystemConnected: true,
                advertisesOpoService: true,
                isLikelyAir6Pro: true
            )
        ]
        if mode == "disconnected" {
            state = Air6ProState()
            logs = [BleLogEntry(direction: "INFO", message: "Bluetooth LE ready · scanning 079A")]
            return
        }
        state = Air6ProState.previewSample()
        logs = [
            BleLogEntry(direction: "TX", message: "AA 00 04 01 00 01 00 (BATTERY_REQ)"),
            BleLogEntry(direction: "RX", message: "AA 00 0A 81 L:92% R:88% C:74%+"),
            BleLogEntry(direction: "TX", message: "AA 00 05 04 04 20 (ANC_DYNAMIC)"),
            BleLogEntry(direction: "RX", message: "AA 00 06 84 OK mode=ANC level=DYNAMIC"),
            BleLogEntry(direction: "RX", message: "AA 00 18 89 MULTIPOINT 2/2 [iPhone 13 mini, DESKTOP-GAMING]")
        ]
        if mode == "finding" {
            state.isFindingBuds = true
            findSecondsRemaining = 42
        }
    }
#endif

    public func onSceneBecameActive() {
        liveActivityActive = liveActivity.isActive
        consumePendingWidgetCommandsIfNeeded()
        if state.connectionStatus == .connected {
            requestFullState()
        } else if state.connectionStatus == .disconnected, bluetoothState == .poweredOn {
            startScan(autoConnect: true)
        }
    }

    // MARK: - Connection & Preview Mode

    public func startScan(autoConnect: Bool = false) {
        guard state.connectionStatus != .preview else { return }
        state.lastError = nil
        transport.startScanning(autoConnect: autoConnect)
    }

    public func stopScan() {
        transport.stopScanning()
    }

    public func connect(to item: DiscoveredPeripheralItem) {
        haptics.trigger(.tap)
        state.lastError = nil
        prefs.lastPeripheralUUID = item.id.uuidString
        transport.connect(peripheralID: item.id)
    }

    public func disconnect() {
        haptics.trigger(.toggleOff)
        stopFindBudsTimer()
        state.isFindingBuds = false
        if state.connectionStatus == .preview {
            state = Air6ProState()
            syncExternalSurfaces()
            return
        }
        transport.disconnect()
    }

    public func togglePreviewMode() {
        if state.connectionStatus == .preview {
            haptics.trigger(.toggleOff)
            stopFindBudsTimer()
            state = Air6ProState()
            syncExternalSurfaces()
        } else {
            haptics.trigger(.connected)
            transport.disconnect()
            state = Air6ProState.previewSample()
            if prefs.autoLiveActivity {
                liveActivity.startOrUpdate(with: state)
                liveActivityActive = liveActivity.isActive
            }
            syncExternalSurfaces()
        }
    }

    // MARK: - Full State Query (Verified OPOv1 Sequence)

    public func requestFullState() {
        guard state.connectionStatus == .connected else { return }
        refreshTask?.cancel()
        refreshTask = Task { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.subscriptionSet(), label: "SUBSCRIPTION_SET")
            self.transport.enqueueWrite(self.proto.batteryRequest(), label: "BATTERY_REQ")
            self.transport.enqueueWrite(self.proto.statusRequest(), label: "STATUS_REQ")
            self.transport.enqueueWrite(self.proto.noiseModeRequest(), label: "ANC_MODE_REQ")
            self.transport.enqueueWrite(self.proto.ancCycleModesRequest(), label: "ANC_CYCLE_REQ")
            self.transport.enqueueWrite(self.proto.eqPresetRequest(), label: "EQ_PRESET_REQ")
            self.transport.enqueueWrite(
                self.proto.miscConfigRequest(keys: [
                    .wearDetection, .gameMode, .vocalEnhance,
                    .multipoint, .ldac, .autoVolume, .spatialAudio
                ]),
                label: "MISC_BATCH_REQ"
            )
            self.transport.enqueueWrite(self.proto.touchConfigRequest(), label: "TOUCH_REQ")
            self.transport.enqueueWrite(self.proto.multipointDevicesRequest(), label: "MULTIPOINT_REQ")
            self.transport.enqueueWrite(self.proto.firmwareRequest(), label: "FIRMWARE_REQ")
        }
    }

    public func refreshMultipointDevices() {
        haptics.trigger(.tap)
        if state.connectionStatus == .connected {
            transport.enqueueWrite(proto.multipointDevicesRequest(), label: "MULTIPOINT_REQ")
        }
    }

    // MARK: - Noise Control & ANC Depth

    public func setNoiseMode(_ mode: NoiseMode) {
        switch mode {
        case .anc: haptics.trigger(.ancSwitch)
        case .transparency: haptics.trigger(.transparencySwitch)
        case .off: haptics.trigger(.modeOffSwitch)
        }

        state.noiseMode = mode
        state.lastSyncedAt = Date()
        syncExternalSurfaces()

        guard state.connectionStatus == .connected else { return }
        let level: AncLevel? = (mode == .anc) ? state.ancLevel : nil
        let packet = proto.setNoiseMode(mode, level: level, profile: effectiveAncWireProfile)
        transport.enqueueWrite(packet, label: "SET_NOISE(\(mode.rawValue))")
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.noiseModeRequest(), label: "ANC_VERIFY")
        }
    }

    @discardableResult
    public func cycleNoiseMode() -> NoiseMode {
        let next = state.noiseMode.nextInCycle(mask: state.ancCycleMask)
        setNoiseMode(next)
        return next
    }

    public func setAncLevel(_ level: AncLevel) {
        haptics.trigger(.ancDepthTick)
        state.noiseMode = .anc
        state.ancLevel = level
        state.lastSyncedAt = Date()
        syncExternalSurfaces()

        guard state.connectionStatus == .connected else { return }
        let packet = proto.setNoiseMode(.anc, level: level, profile: .extendedAir6Pro)
        transport.enqueueWrite(packet, label: "SET_ANC_LEVEL(\(level.rawValue))")
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.noiseModeRequest(), label: "ANC_VERIFY")
        }
    }

    public func toggleAncCycleMode(_ mode: NoiseMode) {
        let current = AncCycleMask(rawValue: state.ancCycleMask)
        guard let next = current.toggling(mode) else {
            haptics.trigger(.warning)
            return
        }
        haptics.trigger(.tap)
        state.ancCycleMask = next.rawValue
        syncExternalSurfaces()

        guard state.connectionStatus == .connected else { return }
        transport.enqueueWrite(proto.setAncCycleModes(mask: next.rawValue), label: "SET_CYCLE(\(next.rawValue))")
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.ancCycleModesRequest(), label: "CYCLE_VERIFY")
        }
    }

    // MARK: - Two Connected Devices (Multipoint)

    public func setMultipointEnabled(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.multipointEnabled = enabled
        syncExternalSurfaces()

        guard state.connectionStatus == .connected else { return }
        transport.enqueueWrite(proto.setMiscConfig(key: .multipoint, enabled: enabled), label: "SET_MULTIPOINT(\(enabled))")
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.multipointDevicesRequest(), label: "MULTIPOINT_REFRESH")
        }
    }

    public func setMultipointDeviceConnected(_ device: MultipointDevice, connect: Bool) {
        haptics.trigger(connect ? .toggleOn : .toggleOff)

        // Optimistic update
        state.multipointDevices = state.multipointDevices.map { item in
            if item.mac == device.mac {
                return MultipointDevice(mac: item.mac, name: item.name, isConnected: connect)
            }
            return item
        }
        syncExternalSurfaces()

        guard state.connectionStatus == .connected,
              let packet = proto.setMultipointDevice(mac: device.mac, connect: connect) else {
            return
        }
        transport.enqueueWrite(packet, label: "SET_MP_DEV(\(device.mac),\(connect))")
        scheduleSettleQuery(delayNs: 450_000_000) { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.multipointDevicesRequest(), label: "MULTIPOINT_VERIFY")
        }
    }

    // MARK: - Audio & Feature Switches

    public func setEqPreset(_ preset: EqPreset) {
        haptics.trigger(.ancDepthTick)
        state.eqPreset = preset
        guard state.connectionStatus == .connected else { return }
        transport.enqueueWrite(proto.setEqPreset(preset), label: "SET_EQ(\(preset.rawValue))")
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.eqPresetRequest(), label: "EQ_VERIFY")
        }
    }

    public func setSpatialAudio(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.spatialAudio = enabled
        syncExternalSurfaces()
        sendMisc(.spatialAudio, enabled: enabled)
    }

    public func setGameMode(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.gameMode = enabled
        syncExternalSurfaces()
        sendMisc(.gameMode, enabled: enabled)
    }

    public func setAutoVolume(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.autoVolume = enabled
        sendMisc(.autoVolume, enabled: enabled)
    }

    public func setWearDetection(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.wearDetection = enabled
        sendMisc(.wearDetection, enabled: enabled)
    }

    public func setVocalEnhance(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.vocalEnhance = enabled
        sendMisc(.vocalEnhance, enabled: enabled)
    }

    public func setLdacEnabled(_ enabled: Bool) {
        haptics.trigger(enabled ? .toggleOn : .toggleOff)
        state.ldacEnabled = enabled
        sendMisc(.ldac, enabled: enabled)
    }

    private func sendMisc(_ key: OpoMiscKey, enabled: Bool) {
        guard state.connectionStatus == .connected else { return }
        transport.enqueueWrite(proto.setMiscConfig(key: key, enabled: enabled), label: "SET_MISC(\(key.rawValue),\(enabled))")
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.miscConfigRequest(keys: [key]), label: "MISC_VERIFY")
        }
    }

    // MARK: - Touch Gestures

    public func setTouchAction(side: TouchSide, gesture: TouchGesture, action: TouchAction) {
        haptics.trigger(.tap)
        var pair = state.touchBindings[gesture] ?? TouchBindingPair(left: .off, right: .off)
        switch side {
        case .left: pair.left = action
        case .right: pair.right = action
        case .both:
            pair.left = action
            pair.right = action
        }
        state.touchBindings[gesture] = pair

        guard state.connectionStatus == .connected else { return }
        transport.enqueueWrite(
            proto.setTouchConfig(side: side, gesture: gesture, action: action),
            label: "SET_TOUCH(\(side.rawValue),\(gesture.rawValue),\(action.rawValue))"
        )
        scheduleSettleQuery { [weak self] in
            guard let self else { return }
            self.transport.enqueueWrite(self.proto.touchConfigRequest(), label: "TOUCH_VERIFY")
        }
    }

    // MARK: - Find My Earbuds (15s Auto-Stop Safety Timer)

    public func toggleFindBuds() {
        setFindBuds(!state.isFindingBuds)
    }

    public func setFindBuds(_ start: Bool) {
        haptics.trigger(start ? .findPing : .toggleOff)
        state.isFindingBuds = start
        syncExternalSurfaces()

        if start {
            startFindBudsTimer()
        } else {
            stopFindBudsTimer()
        }

        guard state.connectionStatus == .connected else { return }
        transport.enqueueWrite(proto.setFindDevice(start: start), label: "FIND_DEVICE(\(start))")
    }

    private func startFindBudsTimer() {
        findTimerTask?.cancel()
        findSecondsRemaining = 15
        findTimerTask = Task { [weak self] in
            while let self, !Task.isCancelled, self.findSecondsRemaining > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                self.findSecondsRemaining -= 1
                if self.findSecondsRemaining > 0 && self.findSecondsRemaining % 3 == 0 {
                    self.haptics.trigger(.findPing)
                }
            }
            guard let self, !Task.isCancelled else { return }
            if self.state.isFindingBuds {
                self.setFindBuds(false)
            }
        }
    }

    private func stopFindBudsTimer() {
        findTimerTask?.cancel()
        findTimerTask = nil
        findSecondsRemaining = 0
    }

    // MARK: - Live Activity & External Surfaces

    public func toggleLiveActivity() {
        haptics.trigger(.tap)
        if liveActivity.isActive {
            liveActivity.endAll()
            liveActivityActive = false
        } else {
            liveActivity.startOrUpdate(with: state)
            liveActivityActive = liveActivity.isActive
        }
    }

    public func syncExternalSurfaces() {
        let snapshot = SharedBudsSnapshot(from: state)
        sharedStore.saveSnapshot(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
        liveActivity.updateIfActive(with: state)
        liveActivityActive = liveActivity.isActive
    }

    // MARK: - Deep Links & Quick Actions & Widget Command Queue

    public func handleDeepLink(_ url: URL) {
        guard let link = Air6ProDeepLink(url: url) else { return }
        switch link {
        case .home:
            selectedTab = .home
        case .audio:
            selectedTab = .audio
        case .gestures:
            selectedTab = .gestures
        case .findBuds:
            selectedTab = .home
            isFindSheetPresented = true
        case .setNoiseMode(let mode):
            setNoiseMode(mode)
        case .cycleNoiseMode:
            _ = cycleNoiseMode()
        case .toggleGameMode:
            setGameMode(!state.gameMode)
        }
    }

    public func handleQuickAction(type: String) {
        switch type {
        case "com.andrewbpc.air6pro.anc":
            setNoiseMode(.anc)
        case "com.andrewbpc.air6pro.transparency":
            setNoiseMode(.transparency)
        case "com.andrewbpc.air6pro.find":
            selectedTab = .home
            isFindSheetPresented = true
            setFindBuds(true)
        default:
            break
        }
    }

    public func consumePendingWidgetCommandsIfNeeded() {
        guard let cmd = sharedStore.consumePendingCommand() else { return }
        switch cmd.action {
        case .setNoiseMode(let mode):
            setNoiseMode(mode)
        case .cycleNoiseMode:
            _ = cycleNoiseMode()
        case .setAncLevel(let level):
            setAncLevel(level)
        case .setGameMode(let enabled):
            setGameMode(enabled)
        case .toggleGameMode:
            setGameMode(!state.gameMode)
        case .toggleFindBuds:
            toggleFindBuds()
        case .setFindBuds(let active):
            setFindBuds(active)
        case .refreshState:
            requestFullState()
        }
    }

    private func registerDarwinCommandObserver() {
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = Air6ProAppGroup.darwinCommandNotification as CFString
        CFNotificationCenterAddObserver(
            center,
            nil,
            { _, _, _, _, _ in
                Task { @MainActor in
                    Air6ProViewModel.shared.consumePendingWidgetCommandsIfNeeded()
                }
            },
            name,
            nil,
            .deliverImmediately
        )
    }

    private func scheduleSettleQuery(delayNs: UInt64 = 180_000_000, action: @escaping @MainActor () -> Void) {
        settleQueryTask?.cancel()
        settleQueryTask = Task {
            try? await Task.sleep(nanoseconds: delayNs)
            guard !Task.isCancelled else { return }
            action()
        }
    }

    // MARK: - Diagnostics Export

    public func buildDiagnosticsReport() -> String {
        var lines: [String] = []
        lines.append("=== Air 6 Pro (iOS OPOv1 BLE Diagnostics) ===")
        lines.append("Model Target: realme Buds Air 6 Pro")
        lines.append("Connection: \(state.connectionStatus.rawValue)")
        lines.append("Bluetooth State: \(bluetoothState.rawValue)")
        lines.append("Device Name: \(state.deviceName)")
        lines.append("Firmware: \(state.firmwareVersion ?? "unknown")")
        lines.append("ANC Profile: preferred=\(prefs.preferredAncWireProfileRaw), detected=\(state.detectedWireProfile.rawValue)")
        lines.append("Battery: L=\(state.battery.left.map(String.init) ?? "-") R=\(state.battery.right.map(String.init) ?? "-") Case=\(state.battery.caseLevel.map(String.init) ?? "-")")
        lines.append("Noise: mode=\(state.noiseMode.rawValue), level=\(state.ancLevel.rawValue), cycleMask=\(state.ancCycleMask)")
        lines.append("Multipoint: enabled=\(state.multipointEnabled), devices=\(state.multipointDevices.count)")
        for d in state.multipointDevices {
            lines.append("  • \(d.displayName) [\(d.mac)] connected=\(d.isConnected)")
        }
        lines.append("")
        lines.append("--- GATT Services & Characteristics ---")
        if discoveredGattSummary.isEmpty {
            lines.append("(none discovered yet)")
        } else {
            lines.append(contentsOf: discoveredGattSummary)
        }
        lines.append("")
        lines.append("--- Recent TX/RX Log (\(logs.count)) ---")
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss.SSS"
        for entry in logs.suffix(80) {
            lines.append("[\(df.string(from: entry.timestamp))] [\(entry.direction)] \(entry.message)")
        }
        return lines.joined(separator: "\n")
    }
}

// MARK: - OpoBLETransportDelegate

extension Air6ProViewModel: OpoBLETransportDelegate {
    public func transportDidChangeBluetoothState(_ state: CBManagerState) {
#if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["AIR6PRO_PREVIEW"] != nil { return }
#endif
        self.bluetoothState = state
    }

    public func transportDidUpdateDiscovered(_ items: [DiscoveredPeripheralItem]) {
        self.discoveredPeripherals = items
    }

    public func transportDidUpdatePhase(_ status: BudsConnectionStatus, peripheralName: String?, peripheralID: UUID?) {
        let wasConnected = state.connectionStatus == .connected
        if state.connectionStatus == .preview && status == .disconnected {
            return
        }
        state.connectionStatus = status
        if let peripheralName, !peripheralName.isEmpty {
            state.deviceName = peripheralName
        }
        if let peripheralID {
            state.peripheralIdentifier = peripheralID.uuidString
        }
        if status == .connected {
            state.lastError = nil
            state.lastSyncedAt = Date()
            if !wasConnected {
                haptics.trigger(.connected)
            }
            requestFullState()
            if prefs.autoLiveActivity {
                liveActivity.startOrUpdate(with: state)
                liveActivityActive = liveActivity.isActive
            }
        } else if status == .disconnected {
            stopFindBudsTimer()
            state.isFindingBuds = false
        }
        syncExternalSurfaces()
    }

    public func transportDidReceiveStandardBattery(_ percent: Int) {
        if !state.battery.hasAnyValue {
            state.battery.left = percent
            state.battery.right = percent
            state.lastSyncedAt = Date()
            syncExternalSurfaces()
        }
    }

    public func transportDidReceiveOpoPacket(_ packet: OpoPacket) {
        guard let command = packet.command else { return }
        state.lastSyncedAt = Date()

        switch command {
        case .batteryResponse:
            if let battery = OpoProtocol.parseBattery(payload: packet.payload) {
                let previous = state.battery
                state.battery = state.battery.merged(with: battery)
                evaluateBatteryNotifications(previous: previous, current: state.battery)
                syncExternalSurfaces()
            }

        case .statusResponse:
            if let wear = OpoProtocol.parseWearStatus(payload: packet.payload) {
                if let left = wear.left { state.wearLeft = left }
                if let right = wear.right { state.wearRight = right }
            }

        case .ancConfigResponse:
            let parsed = OpoProtocol.parseAncConfig(payload: packet.payload, profile: effectiveAncWireProfile)
            if let wire = parsed.observedWireByte, (wire == 8 || wire == 16 || wire == 32) {
                state.detectedWireProfile = .extendedAir6Pro
            }
            if let anc = parsed.ancState {
                state.noiseMode = anc.mode
                if let level = anc.level {
                    state.ancLevel = level
                }
            }
            if let mask = parsed.cycleMask {
                state.ancCycleMask = mask
            }
            syncExternalSurfaces()

        case .telemetryPush:
            let telemetry = OpoProtocol.parseTelemetry(payload: packet.payload, profile: effectiveAncWireProfile)
            if let wire = telemetry.observedAncByte, (wire == 8 || wire == 16 || wire == 32) {
                state.detectedWireProfile = .extendedAir6Pro
            }
            if let battery = telemetry.battery {
                let previous = state.battery
                state.battery = state.battery.merged(with: battery)
                evaluateBatteryNotifications(previous: previous, current: state.battery)
            }
            if let left = telemetry.wearLeft { state.wearLeft = left }
            if let right = telemetry.wearRight { state.wearRight = right }
            if let anc = telemetry.ancState {
                state.noiseMode = anc.mode
                if let level = anc.level { state.ancLevel = level }
            }
            syncExternalSurfaces()

        case .miscConfigResponse:
            let map = OpoProtocol.parseMiscConfig(payload: packet.payload)
            applyMiscMap(map)
            syncExternalSurfaces()

        case .snapshotPush:
            let map = OpoProtocol.parseSnapshot(payload: packet.payload)
            applyMiscMap(map)
            syncExternalSurfaces()

        case .eqPresetResponse:
            if let eq = OpoProtocol.parseEqPreset(payload: packet.payload) {
                state.eqPreset = eq
            }

        case .touchConfigResponse:
            let bindings = OpoProtocol.parseTouchConfig(payload: packet.payload)
            if !bindings.isEmpty {
                for (gesture, pair) in bindings {
                    state.touchBindings[gesture] = pair
                }
            }

        case .multipointDevicesResponse:
            state.multipointDevices = OpoProtocol.parseMultipointDevices(payload: packet.payload)
            syncExternalSurfaces()

        case .firmwareResponse:
            if let fw = OpoProtocol.parseFirmware(payload: packet.payload) {
                state.firmwareVersion = fw
            }

        case .findPhone:
            state.findPhoneAlertActive = true
            haptics.trigger(.findPing)

        default:
            break
        }
    }

    public func transportDidAppendLog(_ entry: BleLogEntry) {
        logs.append(entry)
        if logs.count > 200 {
            logs.removeFirst(logs.count - 200)
        }
    }

    public func transportDidReportError(_ message: String) {
        state.lastError = message
        haptics.trigger(.error)
    }

    private func evaluateBatteryNotifications(previous: BatteryState, current: BatteryState) {
        guard prefs.notifyBatteryAlerts else { return }
        let eval = BudsNotificationEngine.evaluateBatteryTransition(
            previous: previous,
            current: current,
            alertState: batteryAlertState
        )
        batteryAlertState = eval.state
        if !eval.notifications.isEmpty {
            Task { await notifications.deliver(eval.notifications) }
        }
    }

    private func applyMiscMap(_ map: [UInt8: UInt8]) {
        if let v = map[OpoMiscKey.wearDetection.rawValue] { state.wearDetection = v == 1 }
        if let v = map[OpoMiscKey.gameMode.rawValue] { state.gameMode = v == 1 }
        if let v = map[OpoMiscKey.vocalEnhance.rawValue] { state.vocalEnhance = v == 1 }
        if let v = map[OpoMiscKey.multipoint.rawValue] { state.multipointEnabled = v == 1 }
        if let v = map[OpoMiscKey.ldac.rawValue] { state.ldacEnabled = v == 1 }
        if let v = map[OpoMiscKey.autoVolume.rawValue] { state.autoVolume = v == 1 }
        if let v = map[OpoMiscKey.spatialAudio.rawValue] { state.spatialAudio = v == 1 }
    }
}
