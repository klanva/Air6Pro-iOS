import Foundation
import CoreBluetooth
import BudsCore

public struct DiscoveredPeripheralItem: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let name: String
    public let rssi: Int
    public let isSystemConnected: Bool
    public let advertisesOpoService: Bool
    public let isLikelyAir6Pro: Bool

    public init(
        id: UUID,
        name: String,
        rssi: Int,
        isSystemConnected: Bool,
        advertisesOpoService: Bool,
        isLikelyAir6Pro: Bool
    ) {
        self.id = id
        self.name = name
        self.rssi = rssi
        self.isSystemConnected = isSystemConnected
        self.advertisesOpoService = advertisesOpoService
        self.isLikelyAir6Pro = isLikelyAir6Pro
    }
}

public struct BleLogEntry: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let direction: String
    public let message: String

    public init(id: UUID = UUID(), timestamp: Date = Date(), direction: String, message: String) {
        self.id = id
        self.timestamp = timestamp
        self.direction = direction
        self.message = message
    }
}

@MainActor
public protocol OpoBLETransportDelegate: AnyObject {
    func transportDidChangeBluetoothState(_ state: CBManagerState)
    func transportDidUpdateDiscovered(_ items: [DiscoveredPeripheralItem])
    func transportDidUpdatePhase(_ status: BudsConnectionStatus, peripheralName: String?, peripheralID: UUID?)
    func transportDidReceiveOpoPacket(_ packet: OpoPacket)
    func transportDidReceiveStandardBattery(_ percent: Int)
    func transportDidAppendLog(_ entry: BleLogEntry)
    func transportDidReportError(_ message: String)
}

/// Native iOS CoreBluetooth GATT engine for Realme Buds Air 6 Pro (OPOv1 protocol).
@MainActor
public final class OpoBLETransport: NSObject {
    public weak var delegate: OpoBLETransportDelegate?

    private let opoServiceUUID = CBUUID(string: OpoUUIDs.serviceUUID)
    private let fe2cServiceUUID = CBUUID(string: OpoUUIDs.secondaryServiceUUID)
    private let fe2cNotifyUUID = CBUUID(string: OpoUUIDs.secondaryTelemetryUUID)
    private let batteryServiceUUID = CBUUID(string: OpoUUIDs.standardBatteryServiceUUID)
    private let batteryLevelUUID = CBUUID(string: OpoUUIDs.standardBatteryLevelUUID)

    private var centralManager: CBCentralManager?
    private var peripheralsByID: [UUID: CBPeripheral] = [:]
    private var discoveredItemsByID: [UUID: DiscoveredPeripheralItem] = [:]

    private var activePeripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?
    private var secondaryNotifyCharacteristic: CBCharacteristic?
    private var standardBatteryCharacteristic: CBCharacteristic?

    private var handshakeTask: Task<Void, Never>?
    private var scanStopTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var txQueue: [Data] = []
    private var txDrainTask: Task<Void, Never>?
    private var helloAcked = false
    private var handshakeStarted = false
    private var userRequestedDisconnect = false
    private var autoConnectPreferredID: UUID?

    public private(set) var discoveredGattSummary: [String] = []
    public private(set) var bluetoothState: CBManagerState = .unknown
    public private(set) var isScanning = false

    public override init() {
        super.init()
    }

    public func start(preferredPeripheralUUID: UUID?) {
        self.autoConnectPreferredID = preferredPeripheralUUID
        guard centralManager == nil else {
            if bluetoothState == .poweredOn {
                discoverAndConnectIfPossible(autoConnect: true)
            }
            return
        }
        centralManager = CBCentralManager(
            delegate: self,
            queue: .main,
            options: [CBCentralManagerOptionShowPowerAlertKey: true]
        )
    }

    public func startScanning(autoConnect: Bool = false) {
        guard let central = centralManager else {
            start(preferredPeripheralUUID: autoConnectPreferredID)
            return
        }
        guard central.state == .poweredOn else {
            delegate?.transportDidReportError("Включите Bluetooth на iPhone, чтобы найти Realme Buds Air 6 Pro.")
            return
        }

        userRequestedDisconnect = false
        discoveredItemsByID.removeAll()
        refreshSystemConnectedPeripherals()

        isScanning = true
        if activePeripheral == nil {
            delegate?.transportDidUpdatePhase(.scanning, peripheralName: nil, peripheralID: nil)
        }
        log("BLE", "Запущен поиск BLE-устройств (079A / FE2C / имя Air 6 Pro)")
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )

        scanStopTask?.cancel()
        scanStopTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 14_000_000_000)
            guard let self, !Task.isCancelled else { return }
            self.stopScanning()
        }

        if autoConnect {
            tryAutoConnectFromKnown()
        }
    }

    public func stopScanning() {
        scanStopTask?.cancel()
        scanStopTask = nil
        guard isScanning else { return }
        isScanning = false
        centralManager?.stopScan()
        if activePeripheral == nil {
            delegate?.transportDidUpdatePhase(.disconnected, peripheralName: nil, peripheralID: nil)
        }
        log("BLE", "Поиск остановлен")
    }

    public func connect(peripheralID: UUID) {
        guard let central = centralManager, central.state == .poweredOn else {
            delegate?.transportDidReportError("Bluetooth выключен.")
            return
        }
        guard let peripheral = peripheralsByID[peripheralID] ?? central.retrievePeripherals(withIdentifiers: [peripheralID]).first else {
            delegate?.transportDidReportError("Устройство больше не в зоне видимости. Откройте кейс и обновите поиск.")
            return
        }

        userRequestedDisconnect = false
        reconnectTask?.cancel()
        stopScanning()

        if let current = activePeripheral, current.identifier != peripheral.identifier {
            central.cancelPeripheralConnection(current)
        }

        resetActiveSessionState()
        activePeripheral = peripheral
        peripheral.delegate = self
        autoConnectPreferredID = peripheral.identifier
        delegate?.transportDidUpdatePhase(.connecting, peripheralName: peripheral.name, peripheralID: peripheral.identifier)
        log("BLE", "Подключение к \(peripheral.name ?? peripheral.identifier.uuidString)")
        central.connect(peripheral, options: nil)
    }

    public func disconnect() {
        userRequestedDisconnect = true
        reconnectTask?.cancel()
        handshakeTask?.cancel()
        stopScanning()
        if let peripheral = activePeripheral {
            log("BLE", "Отключение от \(peripheral.name ?? peripheral.identifier.uuidString)")
            centralManager?.cancelPeripheralConnection(peripheral)
        }
        resetActiveSessionState()
        activePeripheral = nil
        delegate?.transportDidUpdatePhase(.disconnected, peripheralName: nil, peripheralID: nil)
    }

    public func enqueueWrite(_ packet: Data, label: String? = nil) {
        txQueue.append(packet)
        if let label {
            log("TX", "\(label) [\(OpoProtocol.hexString(of: packet))]")
        } else {
            log("TX", OpoProtocol.hexString(of: packet))
        }
        drainTxQueueIfNeeded()
    }

    public func clearTxQueue() {
        txQueue.removeAll()
        txDrainTask?.cancel()
        txDrainTask = nil
    }

    // MARK: - Internal Discovery & Handshake

    private func discoverAndConnectIfPossible(autoConnect: Bool) {
        refreshSystemConnectedPeripherals()
        if autoConnect, tryAutoConnectFromKnown() {
            return
        }
        startScanning(autoConnect: autoConnect)
    }

    private func refreshSystemConnectedPeripherals() {
        guard let central = centralManager, central.state == .poweredOn else { return }
        let connected = central.retrieveConnectedPeripherals(withServices: [
            opoServiceUUID,
            fe2cServiceUUID,
            batteryServiceUUID
        ])

        var knownPool = connected
        if let preferred = autoConnectPreferredID {
            let retrieved = central.retrievePeripherals(withIdentifiers: [preferred])
            for p in retrieved where !knownPool.contains(where: { $0.identifier == p.identifier }) {
                knownPool.append(p)
            }
        }

        for peripheral in knownPool {
            peripheralsByID[peripheral.identifier] = peripheral
            let name = peripheral.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let isLikely = OpoUUIDs.matchesAir6ProName(name) || peripheral.identifier == autoConnectPreferredID
            let isSystemConn = connected.contains(where: { $0.identifier == peripheral.identifier })
            guard isLikely || isSystemConn else { continue }
            let item = DiscoveredPeripheralItem(
                id: peripheral.identifier,
                name: name.isEmpty ? "realme Buds Air 6 Pro" : name,
                rssi: -42,
                isSystemConnected: isSystemConn,
                advertisesOpoService: isSystemConn,
                isLikelyAir6Pro: isLikely
            )
            discoveredItemsByID[peripheral.identifier] = item
        }
        publishDiscoveredList()
    }

    @discardableResult
    private func tryAutoConnectFromKnown() -> Bool {
        if let preferred = autoConnectPreferredID, discoveredItemsByID[preferred] != nil {
            connect(peripheralID: preferred)
            return true
        }
        if let air6 = discoveredItemsByID.values.first(where: { $0.isLikelyAir6Pro }) {
            connect(peripheralID: air6.id)
            return true
        }
        return false
    }

    private func publishDiscoveredList() {
        let sorted = discoveredItemsByID.values.sorted { lhs, rhs in
            if lhs.isLikelyAir6Pro != rhs.isLikelyAir6Pro { return lhs.isLikelyAir6Pro }
            if lhs.advertisesOpoService != rhs.advertisesOpoService { return lhs.advertisesOpoService }
            if lhs.isSystemConnected != rhs.isSystemConnected { return lhs.isSystemConnected }
            return lhs.rssi > rhs.rssi
        }
        delegate?.transportDidUpdateDiscovered(sorted)
    }

    private func resetActiveSessionState() {
        handshakeTask?.cancel()
        handshakeTask = nil
        clearTxQueue()
        writeCharacteristic = nil
        notifyCharacteristic = nil
        secondaryNotifyCharacteristic = nil
        standardBatteryCharacteristic = nil
        helloAcked = false
        handshakeStarted = false
        discoveredGattSummary = []
    }

    private func beginOpoHandshakeIfReady() {
        guard !handshakeStarted,
              let peripheral = activePeripheral,
              let writeChar = writeCharacteristic else {
            return
        }
        handshakeStarted = true
        delegate?.transportDidUpdatePhase(.handshaking, peripheralName: peripheral.name, peripheralID: peripheral.identifier)
        log("BLE", "Начат OPOv1 BLE Handshake (Hello -> Register)")

        handshakeTask?.cancel()
        handshakeTask = Task { [weak self] in
            guard let self else { return }
            self.writeRawImmediate(OpoProtocol.bleHello, to: peripheral, characteristic: writeChar, label: "BLE_HELLO")

            // Wait up to 1800ms for any hello ack / telemetry response (matches BleTransport.HELLO_SETTLE_MS)
            for _ in 0..<18 {
                if Task.isCancelled { return }
                if self.helloAcked { break }
                try? await Task.sleep(nanoseconds: 100_000_000)
            }

            if Task.isCancelled { return }
            self.writeRawImmediate(OpoProtocol.bleRegister, to: peripheral, characteristic: writeChar, label: "BLE_REGISTER")
            try? await Task.sleep(nanoseconds: 900_000_000)
            if Task.isCancelled { return }

            self.log("BLE", "Handshake завершён — канал OPOv1 готов")
            self.delegate?.transportDidUpdatePhase(.connected, peripheralName: peripheral.name, peripheralID: peripheral.identifier)
        }
    }

    private func writeRawImmediate(_ data: Data, to peripheral: CBPeripheral, characteristic: CBCharacteristic, label: String) {
        let type: CBCharacteristicWriteType = characteristic.properties.contains(.writeWithoutResponse)
            ? .withoutResponse
            : .withResponse
        log("TX", "\(label) [\(OpoProtocol.hexString(of: data))]")
        peripheral.writeValue(data, for: characteristic, type: type)
    }

    private func drainTxQueueIfNeeded() {
        guard txDrainTask == nil else { return }
        txDrainTask = Task { [weak self] in
            defer { self?.txDrainTask = nil }
            while let self, !Task.isCancelled, !self.txQueue.isEmpty {
                let packet = self.txQueue.removeFirst()
                if let peripheral = self.activePeripheral,
                   let writeChar = self.writeCharacteristic,
                   peripheral.state == .connected {
                    let type: CBCharacteristicWriteType = writeChar.properties.contains(.writeWithoutResponse)
                        ? .withoutResponse
                        : .withResponse
                    peripheral.writeValue(packet, for: writeChar, type: type)
                }
                // Respect verified OPOv1 inter-frame TX gap (120 ms)
                try? await Task.sleep(nanoseconds: 120_000_000)
            }
        }
    }

    private func log(_ direction: String, _ message: String) {
        delegate?.transportDidAppendLog(BleLogEntry(direction: direction, message: message))
    }
}

// MARK: - CBCentralManagerDelegate

extension OpoBLETransport: CBCentralManagerDelegate {
    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        MainActor.assumeIsolated {
            bluetoothState = central.state
            delegate?.transportDidChangeBluetoothState(central.state)
            log("BLE", "Состояние Bluetooth: \(central.state.rawValue)")
            if central.state == .poweredOn {
                discoverAndConnectIfPossible(autoConnect: !userRequestedDisconnect)
            } else {
                isScanning = false
                resetActiveSessionState()
                activePeripheral = nil
                delegate?.transportDidUpdatePhase(.disconnected, peripheralName: nil, peripheralID: nil)
            }
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        MainActor.assumeIsolated {
            let localName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
            let serviceUUIDs = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
            let advertisesOpo = serviceUUIDs.contains(opoServiceUUID) || serviceUUIDs.contains(fe2cServiceUUID)
            let isAir6Pro = OpoUUIDs.matchesAir6ProName(localName) || peripheral.identifier == autoConnectPreferredID

            // Keep relevant audio/OPO/named peripherals in the scanner list without cluttering with nameless beacons
            guard isAir6Pro || advertisesOpo || !localName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                return
            }

            peripheralsByID[peripheral.identifier] = peripheral
            let item = DiscoveredPeripheralItem(
                id: peripheral.identifier,
                name: localName.isEmpty ? "realme Buds Air 6 Pro" : localName,
                rssi: RSSI.intValue,
                isSystemConnected: false,
                advertisesOpoService: advertisesOpo,
                isLikelyAir6Pro: isAir6Pro
            )
            discoveredItemsByID[peripheral.identifier] = item
            publishDiscoveredList()

            if activePeripheral == nil, !userRequestedDisconnect, isAir6Pro {
                connect(peripheralID: peripheral.identifier)
            }
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        MainActor.assumeIsolated {
            log("BLE", "GATT подключён к \(peripheral.name ?? peripheral.identifier.uuidString), ищем сервисы…")
            peripheral.delegate = self
            peripheral.discoverServices(nil)
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            let detail = error?.localizedDescription ?? "Неизвестная ошибка BLE"
            log("ERR", "Сбой подключения: \(detail)")
            resetActiveSessionState()
            activePeripheral = nil
            delegate?.transportDidUpdatePhase(.disconnected, peripheralName: nil, peripheralID: nil)
            delegate?.transportDidReportError("Не удалось подключиться: \(detail)")
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        MainActor.assumeIsolated {
            log("BLE", "Отключено: \(error?.localizedDescription ?? "штатно")")
            let lostID = peripheral.identifier
            resetActiveSessionState()
            activePeripheral = nil
            delegate?.transportDidUpdatePhase(.disconnected, peripheralName: nil, peripheralID: nil)

            if !userRequestedDisconnect, bluetoothState == .poweredOn {
                reconnectTask?.cancel()
                reconnectTask = Task { [weak self] in
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                    guard let self, !Task.isCancelled, !self.userRequestedDisconnect, self.activePeripheral == nil else { return }
                    self.connect(peripheralID: lostID)
                }
            }
        }
    }
}

// MARK: - CBPeripheralDelegate

extension OpoBLETransport: CBPeripheralDelegate {
    nonisolated public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        MainActor.assumeIsolated {
            if let error {
                log("ERR", "Ошибка сервисов GATT: \(error.localizedDescription)")
                return
            }
            guard let services = peripheral.services else { return }
            discoveredGattSummary = services.map { "SVC \($0.uuid.uuidString)" }
            log("BLE", "Найдено GATT-сервисов: \(services.count)")

            var foundOpo = false
            for service in services {
                let upper = service.uuid.uuidString.uppercased()
                if service.uuid == opoServiceUUID || upper.contains("079A") {
                    foundOpo = true
                    peripheral.discoverCharacteristics(nil, for: service)
                } else if service.uuid == fe2cServiceUUID || service.uuid == batteryServiceUUID {
                    peripheral.discoverCharacteristics(nil, for: service)
                }
            }

            if !foundOpo {
                // Discover all characteristics so Diagnostics exposes exact firmware UUIDs
                for service in services {
                    peripheral.discoverCharacteristics(nil, for: service)
                }
                log("WARN", "Сервис 0000079A не обнаружен напрямую — проверьте, что наушники сопряжены и открыты.")
            }
        }
    }

    nonisolated public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        MainActor.assumeIsolated {
            if let error {
                log("ERR", "Ошибка характеристик \(service.uuid.uuidString): \(error.localizedDescription)")
                return
            }
            guard let chars = service.characteristics else { return }
            for ch in chars {
                let uuid = ch.uuid.uuidString.uppercased()
                discoveredGattSummary.append("  └ CHR \(uuid) props=\(ch.properties.rawValue)")

                if uuid.hasPrefix(OpoUUIDs.writeCharacteristicPrefix) {
                    writeCharacteristic = ch
                    log("BLE", "Найден Write OPOv1: \(uuid)")
                } else if uuid.hasPrefix(OpoUUIDs.notifyCharacteristicPrefix) {
                    notifyCharacteristic = ch
                    peripheral.setNotifyValue(true, for: ch)
                    log("BLE", "Подписка на Notify OPOv1: \(uuid)")
                } else if ch.uuid == fe2cNotifyUUID {
                    secondaryNotifyCharacteristic = ch
                    peripheral.setNotifyValue(true, for: ch)
                    log("BLE", "Подписка на FE2C Telemetry: \(uuid)")
                } else if ch.uuid == batteryLevelUUID {
                    standardBatteryCharacteristic = ch
                    peripheral.readValue(for: ch)
                    if ch.properties.contains(.notify) {
                        peripheral.setNotifyValue(true, for: ch)
                    }
                } else if service.uuid == opoServiceUUID {
                    // Fallback characteristic matching inside 079A service
                    if writeCharacteristic == nil, (ch.properties.contains(.writeWithoutResponse) || ch.properties.contains(.write)) {
                        writeCharacteristic = ch
                    }
                    if notifyCharacteristic == nil, ch.properties.contains(.notify) {
                        notifyCharacteristic = ch
                        peripheral.setNotifyValue(true, for: ch)
                    }
                }
            }

            if writeCharacteristic != nil && (notifyCharacteristic == nil || notifyCharacteristic?.isNotifying == true) {
                beginOpoHandshakeIfReady()
            }
        }
    }

    nonisolated public func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            if let error {
                log("ERR", "Ошибка подписки \(characteristic.uuid.uuidString): \(error.localizedDescription)")
                return
            }
            if characteristic.uuid == notifyCharacteristic?.uuid, characteristic.isNotifying {
                beginOpoHandshakeIfReady()
            }
        }
    }

    nonisolated public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        MainActor.assumeIsolated {
            if let error {
                log("ERR", "Ошибка чтения \(characteristic.uuid.uuidString): \(error.localizedDescription)")
                return
            }
            guard let data = characteristic.value, !data.isEmpty else { return }

            if characteristic.uuid == batteryLevelUUID {
                let pct = Int(data[0])
                if (0...100).contains(pct) {
                    delegate?.transportDidReceiveStandardBattery(pct)
                }
                return
            }

            helloAcked = true
            log("RX", "\(characteristic.uuid.uuidString.prefix(8)): \(OpoProtocol.hexString(of: data))")
            let frames = OpoProtocol.decodeFrames(from: data)
            for packet in frames {
                delegate?.transportDidReceiveOpoPacket(packet)
            }
        }
    }
}
