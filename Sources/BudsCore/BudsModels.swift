import Foundation

// MARK: - Noise Control & ANC Depth (Realme Buds Air 6 Pro)

public enum NoiseMode: String, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case anc
    case off
    case transparency

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .anc: return "Шумоподавление"
        case .off: return "Выкл"
        case .transparency: return "Прозрачность"
        }
    }

    public var shortTitle: String {
        switch self {
        case .anc: return "Шумодав"
        case .off: return "Выкл"
        case .transparency: return "Прозрачн."
        }
    }

    public var symbolName: String {
        switch self {
        case .anc: return "person.crop.circle.badge.xmark"
        case .off: return "earbuds"
        case .transparency: return "waveform.badge.mic"
        }
    }

    public var compactSymbolName: String {
        switch self {
        case .anc: return "speaker.slash.fill"
        case .off: return "earbuds"
        case .transparency: return "waveform"
        }
    }

    public var cycleBit: Int {
        switch self {
        case .off: return 1
        case .transparency: return 2
        case .anc: return 8
        }
    }

    public func nextInCycle(mask: Int?) -> NoiseMode {
        let effectiveMask = (mask ?? AncCycleMask.all.rawValue)
        let order: [NoiseMode] = [.anc, .transparency, .off]
        let enabled = order.filter { (effectiveMask & $0.cycleBit) != 0 }
        let pool = enabled.count >= 2 ? enabled : order
        guard let idx = pool.firstIndex(of: self) else {
            return pool.first ?? .anc
        }
        return pool[(idx + 1) % pool.count]
    }
}

public enum AncLevel: Int, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case dynamic = 32
    case high = 8
    case normal = 16
    case low = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .dynamic: return "Умный"
        case .high: return "Макс"
        case .normal: return "Средний"
        case .low: return "Мягкий"
        }
    }

    public var subtitle: String {
        switch self {
        case .dynamic: return "Адаптируется к шуму вокруг"
        case .high: return "До 50 дБ — транспорт и улица"
        case .normal: return "Сбалансированный для офиса"
        case .low: return "Лёгкое подавление без давления"
        }
    }

    public var symbolName: String {
        switch self {
        case .dynamic: return "sparkles"
        case .high: return "waveform.path.ecg"
        case .normal: return "slider.horizontal.3"
        case .low: return "leaf"
        }
    }
}

public struct AncCycleMask: OptionSet, Codable, Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let off = AncCycleMask(rawValue: 1)
    public static let transparency = AncCycleMask(rawValue: 2)
    public static let anc = AncCycleMask(rawValue: 8)
    public static let all: AncCycleMask = [.off, .transparency, .anc]

    public var activeCount: Int {
        var count = 0
        if contains(.anc) { count += 1 }
        if contains(.transparency) { count += 1 }
        if contains(.off) { count += 1 }
        return count
    }

    public func toggling(_ mode: NoiseMode) -> AncCycleMask? {
        let bit = AncCycleMask(rawValue: mode.cycleBit)
        var next = self
        if next.contains(bit) {
            next.remove(bit)
        } else {
            next.insert(bit)
        }
        return next.activeCount >= 2 ? next : nil
    }
}

public struct AncState: Equatable, Hashable, Sendable {
    public let mode: NoiseMode
    public let level: AncLevel?

    public init(mode: NoiseMode, level: AncLevel? = nil) {
        self.mode = mode
        self.level = level
    }
}

public enum OpoAncWireProfile: String, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case auto
    case extendedAir6Pro
    case compactBLE

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .auto: return "Авто (Air 6 Pro)"
        case .extendedAir6Pro: return "Расширенный (4/8/16/32)"
        case .compactBLE: return "Компактный BLE (1/2/4)"
        }
    }
}

// MARK: - Equalizer (Realme Buds Air 6 Pro)

public enum EqPreset: Int, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case original = 0
    case deepBass = 1
    case serenade = 2
    case pureBass = 3

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .original: return "Оригинал"
        case .deepBass: return "Глубокий бас"
        case .serenade: return "Серенада"
        case .pureBass: return "Чистый бас"
        }
    }

    public var subtitle: String {
        switch self {
        case .original: return "Фирменная студийная настройка Air 6 Pro"
        case .deepBass: return "Плотный низкий бас для электроники и хип-хопа"
        case .serenade: return "Выразительный вокал и прозрачные средние"
        case .pureBass: return "Упругий суббас без завала высоких частот"
        }
    }

    public var symbolName: String {
        switch self {
        case .original: return "waveform.circle"
        case .deepBass: return "speaker.wave.3"
        case .serenade: return "music.mic"
        case .pureBass: return "hifispeaker"
        }
    }

    /// Relative 7-band preview curve (dB) for Apple Music-style EQ visualizer.
    public var previewCurve: [(label: String, gain: Double)] {
        let bands = ["60 Гц", "150", "400", "1 кГц", "2.4 к", "6 к", "15 кГц"]
        let gains: [Double]
        switch self {
        case .original:
            gains = [0.4, 0.2, 0.0, 0.2, 0.4, 0.3, 0.2]
        case .deepBass:
            gains = [5.2, 4.0, 1.4, -0.4, 0.4, 1.2, 0.8]
        case .serenade:
            gains = [-1.4, -0.6, 1.8, 3.8, 4.2, 2.2, 0.6]
        case .pureBass:
            gains = [4.4, 2.6, 0.0, 0.4, 1.2, 2.4, 2.8]
        }
        return Array(zip(bands, gains))
    }
}

// MARK: - Touch Gestures

public enum TouchSide: Int, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case left = 1
    case right = 2
    case both = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .left: return "Левый"
        case .right: return "Правый"
        case .both: return "Оба"
        }
    }

    public static let selectableSides: [TouchSide] = [.left, .right]
}

public enum TouchGesture: Int, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case doubleTap = 513   // 0x0201
    case tripleTap = 769   // 0x0301
    case hold = 1025       // 0x0401

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .doubleTap: return "Двойное касание"
        case .tripleTap: return "Тройное касание"
        case .hold: return "Удержание"
        }
    }

    public var symbolName: String {
        switch self {
        case .doubleTap: return "hand.tap"
        case .tripleTap: return "hand.tap.fill"
        case .hold: return "hand.point.up.left.and.text"
        }
    }
}

public enum TouchAction: Int, Codable, CaseIterable, Hashable, Sendable, Identifiable {
    case off = 0
    case playPause = 1
    case voiceAssistant = 3
    case voiceAssistantRealme = 4
    case previous = 5
    case next = 6
    case noiseControl = 8
    case volumeUp = 11
    case volumeDown = 12
    case gameMode = 17

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .off: return "Выкл"
        case .playPause: return "Воспроизведение / пауза"
        case .voiceAssistant, .voiceAssistantRealme: return "Siri / Голосовой помощник"
        case .previous: return "Предыдущий трек"
        case .next: return "Следующий трек"
        case .noiseControl: return "Режимы шумоподавления"
        case .volumeUp: return "Громкость выше"
        case .volumeDown: return "Громкость ниже"
        case .gameMode: return "Игровой режим"
        }
    }

    public var symbolName: String {
        switch self {
        case .off: return "nosign"
        case .playPause: return "playpause"
        case .voiceAssistant, .voiceAssistantRealme: return "waveform.circle"
        case .previous: return "backward.end"
        case .next: return "forward.end"
        case .noiseControl: return "earbuds"
        case .volumeUp: return "speaker.plus"
        case .volumeDown: return "speaker.minus"
        case .gameMode: return "gamecontroller"
        }
    }

    /// Clean de-duplicated list for iOS pickers (maps `voiceAssistantRealme` to `.voiceAssistant`).
    public static let pickerOptions: [TouchAction] = [
        .noiseControl,
        .playPause,
        .next,
        .previous,
        .volumeUp,
        .volumeDown,
        .voiceAssistant,
        .gameMode,
        .off
    ]

    public var normalizedForPicker: TouchAction {
        self == .voiceAssistantRealme ? .voiceAssistant : self
    }
}

public struct TouchBindingPair: Codable, Equatable, Hashable, Sendable {
    public var left: TouchAction
    public var right: TouchAction

    public init(left: TouchAction, right: TouchAction) {
        self.left = left
        self.right = right
    }

    public func action(for side: TouchSide) -> TouchAction {
        side == .right ? right : left
    }
}

// MARK: - Wear Status, Battery & Multipoint

public enum WearStatus: Int, Codable, Hashable, Sendable {
    case inCase = 0
    case offEar = 1
    case inEar = 3

    public var title: String {
        switch self {
        case .inCase: return "В кейсе"
        case .offEar: return "Снят"
        case .inEar: return "В ухе"
        }
    }

    public var symbolName: String {
        switch self {
        case .inCase: return "earbuds.case"
        case .offEar: return "earbuds"
        case .inEar: return "ear.badge.checkmark"
        }
    }
}

public struct BatteryState: Codable, Equatable, Hashable, Sendable {
    public var left: Int?
    public var right: Int?
    public var caseLevel: Int?
    public var leftCharging: Bool
    public var rightCharging: Bool
    public var caseCharging: Bool

    public init(
        left: Int? = nil,
        right: Int? = nil,
        caseLevel: Int? = nil,
        leftCharging: Bool = false,
        rightCharging: Bool = false,
        caseCharging: Bool = false
    ) {
        self.left = left
        self.right = right
        self.caseLevel = caseLevel
        self.leftCharging = leftCharging
        self.rightCharging = rightCharging
        self.caseCharging = caseCharging
    }

    public var hasAnyValue: Bool {
        left != nil || right != nil || caseLevel != nil
    }

    public var minEarbudLevel: Int? {
        switch (left, right) {
        case let (l?, r?): return min(l, r)
        case let (l?, nil): return l
        case let (nil, r?): return r
        case (nil, nil): return nil
        }
    }

    public func merged(with incoming: BatteryState) -> BatteryState {
        BatteryState(
            left: incoming.left ?? left,
            right: incoming.right ?? right,
            caseLevel: incoming.caseLevel ?? caseLevel,
            leftCharging: incoming.left != nil ? incoming.leftCharging : leftCharging,
            rightCharging: incoming.right != nil ? incoming.rightCharging : rightCharging,
            caseCharging: incoming.caseLevel != nil ? incoming.caseCharging : caseCharging
        )
    }
}

public struct MultipointDevice: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let mac: String
    public let name: String
    public let isConnected: Bool

    public var id: String { mac }

    public init(mac: String, name: String, isConnected: Bool) {
        self.mac = mac.uppercased()
        self.name = name
        self.isConnected = isConnected
    }

    public var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? mac : trimmed
    }

    public var symbolName: String {
        let lower = name.lowercased()
        if lower.contains("iphone") || lower.contains("pixel") || lower.contains("galaxy") || lower.contains("realme") || lower.contains("phone") || lower.contains("xiaomi") || lower.contains("poco") {
            return "iphone"
        }
        if lower.contains("ipad") || lower.contains("tab") {
            return "ipad"
        }
        if lower.contains("macbook") || lower.contains("laptop") || lower.contains("book") || lower.contains("thinkpad") || lower.contains("asus") || lower.contains("lenovo") {
            return "laptopcomputer"
        }
        if lower.contains("desktop") || lower.contains("pc") || lower.contains("windows") || lower.contains("imac") || lower.contains("mac") {
            return "desktopcomputer"
        }
        if lower.contains("tv") {
            return "appletv"
        }
        return "dot.radiowaves.left.and.right"
    }
}

public enum BudsConnectionStatus: String, Codable, Equatable, Hashable, Sendable {
    case disconnected
    case scanning
    case connecting
    case handshaking
    case connected
    case preview

    public var title: String {
        switch self {
        case .disconnected: return "Не подключены"
        case .scanning: return "Поиск рядом…"
        case .connecting: return "Подключение…"
        case .handshaking: return "Синхронизация…"
        case .connected: return "Подключены"
        case .preview: return "Демо-режим"
        }
    }

    public var isInteractive: Bool {
        self == .connected || self == .preview
    }
}

public struct Air6ProState: Equatable, Sendable {
    public var deviceName: String
    public var peripheralIdentifier: String?
    public var connectionStatus: BudsConnectionStatus
    public var battery: BatteryState
    public var wearLeft: WearStatus?
    public var wearRight: WearStatus?
    public var noiseMode: NoiseMode
    public var ancLevel: AncLevel
    public var ancCycleMask: Int
    public var eqPreset: EqPreset
    public var firmwareVersion: String?
    public var spatialAudio: Bool
    public var gameMode: Bool
    public var autoVolume: Bool
    public var wearDetection: Bool
    public var vocalEnhance: Bool
    public var ldacEnabled: Bool
    public var multipointEnabled: Bool
    public var multipointDevices: [MultipointDevice]
    public var touchBindings: [TouchGesture: TouchBindingPair]
    public var isFindingBuds: Bool
    public var findPhoneAlertActive: Bool
    public var detectedWireProfile: OpoAncWireProfile
    public var lastSyncedAt: Date?
    public var lastError: String?

    public init(
        deviceName: String = "realme Buds Air 6 Pro",
        peripheralIdentifier: String? = nil,
        connectionStatus: BudsConnectionStatus = .disconnected,
        battery: BatteryState = BatteryState(),
        wearLeft: WearStatus? = nil,
        wearRight: WearStatus? = nil,
        noiseMode: NoiseMode = .anc,
        ancLevel: AncLevel = .dynamic,
        ancCycleMask: Int = AncCycleMask.all.rawValue,
        eqPreset: EqPreset = .original,
        firmwareVersion: String? = nil,
        spatialAudio: Bool = false,
        gameMode: Bool = false,
        autoVolume: Bool = false,
        wearDetection: Bool = true,
        vocalEnhance: Bool = false,
        ldacEnabled: Bool = false,
        multipointEnabled: Bool = true,
        multipointDevices: [MultipointDevice] = [],
        touchBindings: [TouchGesture: TouchBindingPair] = Air6ProState.defaultTouchBindings,
        isFindingBuds: Bool = false,
        findPhoneAlertActive: Bool = false,
        detectedWireProfile: OpoAncWireProfile = .extendedAir6Pro,
        lastSyncedAt: Date? = nil,
        lastError: String? = nil
    ) {
        self.deviceName = deviceName
        self.peripheralIdentifier = peripheralIdentifier
        self.connectionStatus = connectionStatus
        self.battery = battery
        self.wearLeft = wearLeft
        self.wearRight = wearRight
        self.noiseMode = noiseMode
        self.ancLevel = ancLevel
        self.ancCycleMask = ancCycleMask
        self.eqPreset = eqPreset
        self.firmwareVersion = firmwareVersion
        self.spatialAudio = spatialAudio
        self.gameMode = gameMode
        self.autoVolume = autoVolume
        self.wearDetection = wearDetection
        self.vocalEnhance = vocalEnhance
        self.ldacEnabled = ldacEnabled
        self.multipointEnabled = multipointEnabled
        self.multipointDevices = multipointDevices
        self.touchBindings = touchBindings
        self.isFindingBuds = isFindingBuds
        self.findPhoneAlertActive = findPhoneAlertActive
        self.detectedWireProfile = detectedWireProfile
        self.lastSyncedAt = lastSyncedAt
        self.lastError = lastError
    }

    public static let defaultTouchBindings: [TouchGesture: TouchBindingPair] = [
        .doubleTap: TouchBindingPair(left: .playPause, right: .playPause),
        .tripleTap: TouchBindingPair(left: .previous, right: .next),
        .hold: TouchBindingPair(left: .noiseControl, right: .noiseControl)
    ]

    public var connectedMultipointCount: Int {
        multipointDevices.filter(\.isConnected).count
    }

    public var bothInCase: Bool {
        wearLeft == .inCase && wearRight == .inCase
    }

    public var wearSummaryText: String? {
        switch (wearLeft, wearRight) {
        case (.inEar, .inEar): return "Оба наушника в ушах"
        case (.inCase, .inCase): return "В зарядном кейсе"
        case (.inEar, .inCase): return "Левый в ухе · Правый в кейсе"
        case (.inCase, .inEar): return "Правый в ухе · Левый в кейсе"
        case (.inEar, _): return "Левый в ухе"
        case (_, .inEar): return "Правый в ухе"
        case (.offEar, .offEar): return "Сняты"
        default: return nil
        }
    }

    public static func previewSample(now: Date = Date()) -> Air6ProState {
        Air6ProState(
            deviceName: "realme Buds Air 6 Pro",
            peripheralIdentifier: "PREVIEW-AIR6PRO",
            connectionStatus: .preview,
            battery: BatteryState(
                left: 92,
                right: 88,
                caseLevel: 74,
                leftCharging: false,
                rightCharging: false,
                caseCharging: true
            ),
            wearLeft: .inEar,
            wearRight: .inEar,
            noiseMode: .anc,
            ancLevel: .dynamic,
            ancCycleMask: AncCycleMask.all.rawValue,
            eqPreset: .deepBass,
            firmwareVersion: "1.1.0.142",
            spatialAudio: true,
            gameMode: false,
            autoVolume: true,
            wearDetection: true,
            vocalEnhance: false,
            ldacEnabled: false,
            multipointEnabled: true,
            multipointDevices: [
                MultipointDevice(mac: "A4:83:E7:21:9B:40", name: "iPhone 13 mini", isConnected: true),
                MultipointDevice(mac: "D8:BB:C1:4F:02:19", name: "DESKTOP-GAMING", isConnected: true)
            ],
            touchBindings: defaultTouchBindings,
            isFindingBuds: false,
            findPhoneAlertActive: false,
            detectedWireProfile: .extendedAir6Pro,
            lastSyncedAt: now,
            lastError: nil
        )
    }
}
