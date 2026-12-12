import Foundation

// MARK: - Verified OPOv1 Wire Protocol (Realme Buds Air 6 Pro)

public enum OpoUUIDs {
    /// Primary OPOv1 BLE GATT Service UUID
    public static let serviceUUID = "0000079A-D102-11E1-9B23-00025B00A5A5"
    /// Write Characteristic prefix (`0100079a...`, WRITE_TYPE_NO_RESPONSE)
    public static let writeCharacteristicPrefix = "0100079A"
    public static let writeCharacteristicUUID = "0100079A-D102-11E1-9B23-00025B00A5A5"
    /// Notify Characteristic prefix (`0200079a...`)
    public static let notifyCharacteristicPrefix = "0200079A"
    public static let notifyCharacteristicUUID = "0200079A-D102-11E1-9B23-00025B00A5A5"
    /// Secondary telemetry service/characteristic observed on Realme Air series
    public static let secondaryServiceUUID = "FE2C"
    public static let secondaryTelemetryUUID = "FE2C123A-8366-4814-8EB0-01DE32100BEA"
    /// Standard BLE Battery Service fallback
    public static let standardBatteryServiceUUID = "180F"
    public static let standardBatteryLevelUUID = "2A19"

    /// Device name tokens matching Realme Buds Air 6 Pro
    public static func matchesAir6ProName(_ rawName: String?) -> Bool {
        guard let rawName else { return false }
        let normalized = rawName.lowercased().filter { $0.isLetter || $0.isNumber }
        return normalized.contains("realmebudsair6pro")
            || normalized.contains("budsair6pro")
            || normalized.contains("air6pro")
    }
}

public enum OpoCommand: UInt16, Hashable, Sendable {
    case batteryRequest = 262            // 0x0106
    case batteryResponse = 33030         // 0x8106
    case telemetryPush = 1026            // 0x0402
    case subscriptionEvent = 516         // 0x0204
    case subscriptionSet = 517           // 0x0205
    case subscriptionAck = 33285         // 0x8205
    case statusRequest = 265             // 0x0109
    case statusResponse = 33033          // 0x8109
    case firmwareRequest = 261           // 0x0105
    case firmwareResponse = 33029        // 0x8105
    case ancConfigRequest = 268          // 0x010C
    case ancConfigResponse = 33036       // 0x810C
    case ancConfigSet = 1028             // 0x0404
    case ancConfigAck = 33796            // 0x8404
    case miscConfigRequest = 269         // 0x010D
    case miscConfigResponse = 33037      // 0x810D
    case miscConfigSet = 1027            // 0x0403
    case miscConfigAck = 33795           // 0x8403
    case eqPresetRequest = 271           // 0x010F
    case eqPresetResponse = 33039        // 0x810F
    case eqPresetSet = 1030              // 0x0406
    case eqPresetAck = 33798             // 0x8406
    case touchConfigRequest = 264        // 0x0108
    case touchConfigResponse = 33032     // 0x8108
    case touchConfigSet = 1025           // 0x0401
    case touchConfigAck = 33793          // 0x8401
    case multipointDevicesRequest = 274  // 0x0112
    case multipointDevicesResponse = 33042 // 0x8112
    case multipointDevicesSet = 1035     // 0x040B
    case multipointDevicesAck = 33803    // 0x840B
    case findPhone = 1282                // 0x0502
    case findDeviceSet = 1024            // 0x0400
    case findDeviceAck = 33792           // 0x8400
    case eqAllRequest = 290
    case eqAllResponse = 33058
    case bassEngineRequest = 292
    case bassEngineResponse = 33060
    case bassEngineSet = 1051
    case spatialModeNotify = 1296
    case spatialModeSet = 1058
    case codecTypeRequest = 276
    case codecTypeResponse = 33044
    case snapshotPush = 1283             // 0x0503
}

public enum OpoMiscKey: UInt8, CaseIterable, Sendable {
    case wearDetection = 4
    case gameMode = 6
    case vocalEnhance = 9
    case hearingEnhance = 11
    case multipoint = 17
    case ldac = 24
    case autoVolume = 26
    case spatialAudio = 27
    case bassEngine = 29
}

public struct OpoPacket: Equatable, Sendable {
    public let commandCode: UInt16
    public let sequence: UInt8
    public let payload: Data

    public var command: OpoCommand? {
        OpoCommand(rawValue: commandCode)
    }

    public init(commandCode: UInt16, sequence: UInt8, payload: Data) {
        self.commandCode = commandCode
        self.sequence = sequence
        self.payload = payload
    }
}

public struct OpoAncConfigResult: Equatable, Sendable {
    public let ancState: AncState?
    public let cycleMask: Int?
    public let observedWireByte: UInt8?

    public init(ancState: AncState? = nil, cycleMask: Int? = nil, observedWireByte: UInt8? = nil) {
        self.ancState = ancState
        self.cycleMask = cycleMask
        self.observedWireByte = observedWireByte
    }
}

public struct OpoTelemetryResult: Equatable, Sendable {
    public let battery: BatteryState?
    public let wearLeft: WearStatus?
    public let wearRight: WearStatus?
    public let ancState: AncState?
    public let observedAncByte: UInt8?

    public init(
        battery: BatteryState? = nil,
        wearLeft: WearStatus? = nil,
        wearRight: WearStatus? = nil,
        ancState: AncState? = nil,
        observedAncByte: UInt8? = nil
    ) {
        self.battery = battery
        self.wearLeft = wearLeft
        self.wearRight = wearRight
        self.ancState = ancState
        self.observedAncByte = observedAncByte
    }
}

public struct OpoProtocol: Sendable {
    public static let preamble: UInt8 = 0xAA
    public static let headerSize = 9
    public static let subscriptionMagic: UInt8 = 0x09

    /// Verified BLE GATT Handshake Frame 1 (`bleHello`)
    public static let bleHello = Data([0xAA, 0x07, 0x00, 0x00, 0x00, 0x01, 0x23, 0x00, 0x00, 0x12])
    /// Verified BLE GATT Handshake Frame 2 (`bleRegister`)
    public static let bleRegister = Data([0xAA, 0x0C, 0x00, 0x00, 0x00, 0x85, 0x41, 0x05, 0x00, 0x00, 0xB5, 0x50, 0xA0, 0x69])

    public private(set) var sequence: UInt8

    public init(initialSequence: UInt8 = 0) {
        self.sequence = initialSequence
    }

    // MARK: - Core Framing

    public mutating func encode(command: OpoCommand, payload: [UInt8] = []) -> Data {
        let totalSize = Self.headerSize + payload.count
        let declaredLength = totalSize - 2
        precondition(declaredLength >= 0 && declaredLength <= 255, "OPOv1 payload too large: \(declaredLength)")

        let seq = sequence
        sequence &+= 1

        let cmd = command.rawValue
        let payLen = UInt16(payload.count)

        var bytes = [UInt8]()
        bytes.reserveCapacity(totalSize)
        bytes.append(Self.preamble)
        bytes.append(UInt8(declaredLength))
        bytes.append(0x00)
        bytes.append(0x00)
        bytes.append(UInt8(cmd & 0xFF))
        bytes.append(UInt8((cmd >> 8) & 0xFF))
        bytes.append(seq)
        bytes.append(UInt8(payLen & 0xFF))
        bytes.append(UInt8((payLen >> 8) & 0xFF))
        bytes.append(contentsOf: payload)
        return Data(bytes)
    }

    public static func decode(frame: Data) -> OpoPacket? {
        let bytes = [UInt8](frame)
        guard bytes.count >= headerSize, bytes[0] == preamble else {
            return nil
        }
        let declared = Int(bytes[1])
        guard declared + 2 <= bytes.count else {
            return nil
        }
        let commandCode = UInt16(bytes[4]) | (UInt16(bytes[5]) << 8)
        let seq = bytes[6]
        let payloadLength = Int(UInt16(bytes[7]) | (UInt16(bytes[8]) << 8))
        guard headerSize + payloadLength <= bytes.count else {
            return nil
        }
        let payload = Data(bytes[headerSize ..< (headerSize + payloadLength)])
        return OpoPacket(commandCode: commandCode, sequence: seq, payload: payload)
    }

    /// Extracts all complete OPOv1 frames from a BLE notify chunk (handles coalesced packets).
    public static func decodeFrames(from data: Data) -> [OpoPacket] {
        let bytes = [UInt8](data)
        var results: [OpoPacket] = []
        var offset = 0
        while offset + headerSize <= bytes.count {
            guard bytes[offset] == preamble else {
                offset += 1
                continue
            }
            let declared = Int(bytes[offset + 1])
            let frameLength = declared + 2
            guard frameLength >= headerSize, offset + frameLength <= bytes.count else {
                break
            }
            let slice = Data(bytes[offset ..< (offset + frameLength)])
            if let packet = decode(frame: slice) {
                results.append(packet)
            }
            offset += frameLength
        }
        return results
    }

    // MARK: - Requests & Setters

    public mutating func subscriptionSet(types: [UInt8] = [1, 2, 3, 5, 6]) -> Data {
        encode(command: .subscriptionSet, payload: [Self.subscriptionMagic] + types)
    }

    public mutating func batteryRequest() -> Data {
        encode(command: .batteryRequest)
    }

    public mutating func statusRequest() -> Data {
        encode(command: .statusRequest)
    }

    public mutating func firmwareRequest() -> Data {
        encode(command: .firmwareRequest)
    }

    public mutating func noiseModeRequest() -> Data {
        encode(command: .ancConfigRequest, payload: [1, 1])
    }

    public mutating func ancCycleModesRequest() -> Data {
        encode(command: .ancConfigRequest, payload: [2, 1])
    }

    public mutating func ancDynamicLevelRequest() -> Data {
        encode(command: .ancConfigRequest, payload: [4, 1])
    }

    public mutating func setNoiseMode(
        _ mode: NoiseMode,
        level: AncLevel? = nil,
        profile: OpoAncWireProfile = .extendedAir6Pro
    ) -> Data {
        let wireByte: UInt8
        switch profile {
        case .compactBLE:
            switch mode {
            case .anc: wireByte = 1
            case .transparency: wireByte = 2
            case .off: wireByte = 4
            }
        case .auto, .extendedAir6Pro:
            switch mode {
            case .anc:
                wireByte = UInt8((level ?? .high).rawValue)
            case .transparency:
                wireByte = 2
            case .off:
                wireByte = 1
            }
        }
        return encode(command: .ancConfigSet, payload: [1, 1, wireByte])
    }

    public mutating func setAncCycleModes(mask: Int) -> Data {
        encode(command: .ancConfigSet, payload: [2, 1, UInt8(mask & 0xFF)])
    }

    public mutating func miscConfigRequest(keys: [OpoMiscKey]) -> Data {
        let payload = [UInt8(keys.count)] + keys.map(\.rawValue)
        return encode(command: .miscConfigRequest, payload: payload)
    }

    public mutating func setMiscConfig(key: OpoMiscKey, enabled: Bool) -> Data {
        encode(command: .miscConfigSet, payload: [key.rawValue, enabled ? 1 : 0])
    }

    public mutating func eqPresetRequest() -> Data {
        encode(command: .eqPresetRequest)
    }

    public mutating func setEqPreset(_ preset: EqPreset) -> Data {
        encode(command: .eqPresetSet, payload: [UInt8(preset.rawValue)])
    }

    public mutating func touchConfigRequest() -> Data {
        encode(command: .touchConfigRequest, payload: [2, 3, 1])
    }

    public mutating func setTouchConfig(side: TouchSide, gesture: TouchGesture, action: TouchAction) -> Data {
        let g = UInt16(gesture.rawValue)
        let payload: [UInt8] = [
            1,
            UInt8(side.rawValue),
            UInt8(g & 0xFF),
            UInt8((g >> 8) & 0xFF),
            UInt8(action.rawValue)
        ]
        return encode(command: .touchConfigSet, payload: payload)
    }

    public mutating func multipointDevicesRequest() -> Data {
        encode(command: .multipointDevicesRequest)
    }

    public mutating func setMultipointDevice(mac: String, connect: Bool) -> Data? {
        let cleaned = mac.replacingOccurrences(of: ":", with: "")
            .replacingOccurrences(of: "-", with: "")
        guard cleaned.count == 12 else { return nil }
        var macBytes: [UInt8] = []
        macBytes.reserveCapacity(6)
        var idx = cleaned.startIndex
        for _ in 0..<6 {
            let next = cleaned.index(idx, offsetBy: 2)
            guard let byte = UInt8(cleaned[idx..<next], radix: 16) else { return nil }
            macBytes.append(byte)
            idx = next
        }
        let reversedMac = Array(macBytes.reversed())
        let payload: [UInt8] = [1] + reversedMac + [connect ? 1 : 0]
        return encode(command: .multipointDevicesSet, payload: payload)
    }

    public mutating func setFindDevice(start: Bool) -> Data {
        encode(command: .findDeviceSet, payload: [start ? 1 : 0])
    }

    // MARK: - Parsers

    public static func parseBattery(payload: Data) -> BatteryState? {
        let bytes = [UInt8](payload)
        guard bytes.count >= 2 else { return nil }
        let count = Int(bytes[1])
        var index = 2

        var left: Int?
        var right: Int?
        var caseLevel: Int?
        var leftCharging = false
        var rightCharging = false
        var caseCharging = false

        for _ in 0..<count {
            guard index + 1 < bytes.count else { break }
            let id = bytes[index]
            let raw = bytes[index + 1]
            index += 2
            guard id != 0xFF else { continue }

            let level = Int(raw & 0x7F)
            let charging = (raw & 0x80) != 0
            guard level <= 100 else { continue }

            switch id {
            case 1:
                left = level
                leftCharging = charging
            case 2:
                right = level
                rightCharging = charging
            case 3:
                caseLevel = level == 0 ? nil : level
                caseCharging = charging && caseLevel != nil
            default:
                break
            }
        }

        let state = BatteryState(
            left: left,
            right: right,
            caseLevel: caseLevel,
            leftCharging: leftCharging,
            rightCharging: rightCharging,
            caseCharging: caseCharging
        )
        return state.hasAnyValue ? state : nil
    }

    public static func parseAncWireByte(_ value: UInt8, profile: OpoAncWireProfile = .extendedAir6Pro) -> AncState? {
        if profile == .compactBLE {
            switch value {
            case 1: return AncState(mode: .anc, level: nil)
            case 2: return AncState(mode: .transparency, level: nil)
            case 4: return AncState(mode: .off, level: nil)
            default: return nil
            }
        }
        switch value {
        case 1: return AncState(mode: .off, level: nil)
        case 2: return AncState(mode: .transparency, level: nil)
        case 4: return AncState(mode: .anc, level: .low)
        case 8: return AncState(mode: .anc, level: .high)
        case 16: return AncState(mode: .anc, level: .normal)
        case 32: return AncState(mode: .anc, level: .dynamic)
        default: return nil
        }
    }

    public static func parseAncConfig(
        payload: Data,
        profile: OpoAncWireProfile = .extendedAir6Pro
    ) -> OpoAncConfigResult {
        let bytes = [UInt8](payload)
        guard !bytes.isEmpty else { return OpoAncConfigResult() }

        if bytes.count >= 4, bytes[0] == 0 {
            let type = UInt16(bytes[1]) | (UInt16(bytes[2]) << 8)
            if type == 2 {
                return OpoAncConfigResult(ancState: nil, cycleMask: Int(bytes[3]), observedWireByte: nil)
            }
        }

        let rawByte: UInt8?
        if bytes.count >= 4, bytes[0] == 0 {
            rawByte = bytes[3]
        } else if bytes.count >= 3, bytes[0] == 3 {
            rawByte = bytes[2]
        } else if bytes.count >= 2, bytes[0] == 1 {
            rawByte = bytes[1]
        } else {
            rawByte = nil
        }

        guard let value = rawByte else { return OpoAncConfigResult() }
        return OpoAncConfigResult(
            ancState: parseAncWireByte(value, profile: profile),
            cycleMask: nil,
            observedWireByte: value
        )
    }

    public static func parseTelemetry(
        payload: Data,
        profile: OpoAncWireProfile = .extendedAir6Pro
    ) -> OpoTelemetryResult {
        let bytes = [UInt8](payload)
        guard bytes.count >= 2 else { return OpoTelemetryResult() }

        let type = bytes[0]
        let count = Int(bytes[1])
        var pairs: [(UInt8, UInt8)] = []
        var index = 2
        for _ in 0..<count {
            guard index + 1 < bytes.count else { break }
            pairs.append((bytes[index], bytes[index + 1]))
            index += 2
        }

        switch type {
        case 1:
            var left: Int?
            var right: Int?
            var caseLevel: Int?
            for (id, raw) in pairs {
                let value = Int(raw)
                guard (1...100).contains(value) else { continue }
                switch id {
                case 1: left = value
                case 2: right = value
                case 3: caseLevel = value
                default: break
                }
            }
            let battery = BatteryState(left: left, right: right, caseLevel: caseLevel)
            return OpoTelemetryResult(battery: battery.hasAnyValue ? battery : nil)

        case 2:
            var wearLeft: WearStatus?
            var wearRight: WearStatus?
            for (id, value) in pairs {
                let status = (value == 0 || value == 3) ? WearStatus(rawValue: Int(value)) : nil
                if id == 1 { wearLeft = status }
                if id == 2 { wearRight = status }
            }
            return OpoTelemetryResult(wearLeft: wearLeft, wearRight: wearRight)

        case 3:
            guard count == 1, let first = pairs.first else {
                return OpoTelemetryResult()
            }
            let wireByte = first.1
            return OpoTelemetryResult(
                ancState: parseAncWireByte(wireByte, profile: profile),
                observedAncByte: wireByte
            )

        default:
            return OpoTelemetryResult()
        }
    }

    public static func parseWearStatus(payload: Data) -> (left: WearStatus?, right: WearStatus?)? {
        let bytes = [UInt8](payload)
        guard bytes.count >= 2 else { return nil }
        guard bytes[0] == 0 || bytes[0] == 2 else { return nil }
        let count = Int(bytes[1])
        var index = 2
        var left: WearStatus?
        var right: WearStatus?
        for _ in 0..<count {
            guard index + 1 < bytes.count else { break }
            let id = bytes[index]
            let status = WearStatus(rawValue: Int(bytes[index + 1]))
            if id == 1 { left = status }
            if id == 2 { right = status }
            index += 2
        }
        guard left != nil || right != nil else { return nil }
        return (left, right)
    }

    public static func parseMiscConfig(payload: Data) -> [UInt8: UInt8] {
        let bytes = [UInt8](payload)
        guard bytes.count >= 4, bytes[0] == 0 else { return [:] }
        let count = Int(bytes[1])
        var result: [UInt8: UInt8] = [:]
        var index = 2
        for _ in 0..<count {
            guard index + 1 < bytes.count else { break }
            result[bytes[index]] = bytes[index + 1]
            index += 2
        }
        return result
    }

    public static func parseSnapshot(payload: Data) -> [UInt8: UInt8] {
        let bytes = [UInt8](payload)
        guard !bytes.isEmpty else { return [:] }
        let count = Int(bytes[0])
        var result: [UInt8: UInt8] = [:]
        var index = 1
        for _ in 0..<count {
            guard index + 1 < bytes.count else { break }
            let key = bytes[index]
            let value = bytes[index + 1]
            if value <= 1 {
                result[key] = value
            }
            index += 2
        }
        return result
    }

    public static func parseEqPreset(payload: Data) -> EqPreset? {
        let bytes = [UInt8](payload)
        guard bytes.count >= 2, bytes[0] == 0 else { return nil }
        return EqPreset(rawValue: Int(bytes[1]))
    }

    public static func parseTouchConfig(payload: Data) -> [TouchGesture: TouchBindingPair] {
        let bytes = [UInt8](payload)
        guard bytes.count >= 2, bytes[0] == 0 else { return [:] }

        var perSide: [TouchGesture: [TouchSide: TouchAction]] = [:]
        var index = 2
        while index + 3 < bytes.count {
            let side = TouchSide(rawValue: Int(bytes[index]))
            let gestureCode = Int(UInt16(bytes[index + 1]) | (UInt16(bytes[index + 2]) << 8))
            let gesture = TouchGesture(rawValue: gestureCode)
            let action = TouchAction(rawValue: Int(bytes[index + 3]))
            if let side, let gesture, let action {
                perSide[gesture, default: [:]][side] = action
            }
            index += 4
        }

        var mapped: [TouchGesture: TouchBindingPair] = [:]
        for (gesture, sides) in perSide {
            let fallback = sides[.both] ?? .off
            let left = sides[.left] ?? fallback
            let right = sides[.right] ?? fallback
            mapped[gesture] = TouchBindingPair(left: left, right: right)
        }
        return mapped
    }

    public static func parseMultipointDevices(payload: Data) -> [MultipointDevice] {
        let bytes = [UInt8](payload)
        guard bytes.count >= 2 else { return [] }
        let count = Int(bytes[1])
        var devices: [MultipointDevice] = []
        var index = 2

        for _ in 0..<count {
            guard index + 10 <= bytes.count else { break }
            let macSlice = bytes[index ..< (index + 6)].reversed()
            let mac = macSlice.map { String(format: "%02X", $0) }.joined(separator: ":")
            let flags = bytes[index + 7]
            let isConnected = (flags & 0x02) != 0
            let nameLen = Int(bytes[index + 9])
            let nameStart = index + 10
            guard nameStart + nameLen <= bytes.count else { break }
            let nameData = Data(bytes[nameStart ..< (nameStart + nameLen)])
            let name = String(data: nameData, encoding: .utf8)
                ?? String(data: nameData, encoding: .ascii)
                ?? ""
            devices.append(MultipointDevice(mac: mac, name: name, isConnected: isConnected))
            index = nameStart + nameLen
        }
        return devices
    }

    public static func parseFirmware(payload: Data) -> String? {
        let bytes = [UInt8](payload)
        guard bytes.count >= 3 else { return nil }
        let rawData = Data(bytes[2...])
        guard let rawText = String(data: rawData, encoding: .ascii) else { return nil }
        let trimmed = rawText.trimmingCharacters(in: CharacterSet(charactersIn: "\0").union(.whitespacesAndNewlines))
        guard !trimmed.isEmpty else { return nil }

        let parts = trimmed.split(separator: ",", omittingEmptySubsequences: false).map {
            $0.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard parts.count >= 3, parts.count % 3 == 0 else {
            return trimmed
        }

        var versions: [String] = []
        var i = 0
        while i + 2 < parts.count {
            let type = parts[i + 1]
            let version = parts[i + 2]
            if type == "2", !version.isEmpty {
                versions.append(version)
                if version.contains(".") {
                    break
                }
            }
            i += 3
        }
        return versions.isEmpty ? trimmed : versions.joined(separator: ".")
    }

    public static func hexString(of data: Data) -> String {
        data.map { String(format: "%02X", $0) }.joined(separator: " ")
    }
}
