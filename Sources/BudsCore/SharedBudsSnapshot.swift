import Foundation

// MARK: - App Group Shared Snapshot & Command Relay (Widgets + Control Center + Siri)

public enum Air6ProAppGroup {
    public static let suiteName = "group.com.andrewbpc.air6pro"
    public static let snapshotKey = "air6pro.shared.snapshot.v1"
    public static let pendingCommandKey = "air6pro.shared.pending_command.v1"
    public static let darwinCommandNotification = "com.andrewbpc.air6pro.command.pending"
}

public struct SharedBudsSnapshot: Codable, Equatable, Sendable {
    public var deviceName: String
    public var isConnected: Bool
    public var isPreview: Bool
    public var leftBattery: Int?
    public var rightBattery: Int?
    public var caseBattery: Int?
    public var leftCharging: Bool
    public var rightCharging: Bool
    public var caseCharging: Bool
    public var noiseMode: NoiseMode
    public var ancLevel: AncLevel
    public var ancCycleMask: Int
    public var gameMode: Bool
    public var spatialAudio: Bool
    public var multipointEnabled: Bool
    public var connectedDevices: [MultipointDevice]
    public var isFindingBuds: Bool
    public var updatedAt: Date

    public init(
        deviceName: String = "realme Buds Air 6 Pro",
        isConnected: Bool = false,
        isPreview: Bool = false,
        leftBattery: Int? = nil,
        rightBattery: Int? = nil,
        caseBattery: Int? = nil,
        leftCharging: Bool = false,
        rightCharging: Bool = false,
        caseCharging: Bool = false,
        noiseMode: NoiseMode = .anc,
        ancLevel: AncLevel = .dynamic,
        ancCycleMask: Int = AncCycleMask.all.rawValue,
        gameMode: Bool = false,
        spatialAudio: Bool = false,
        multipointEnabled: Bool = true,
        connectedDevices: [MultipointDevice] = [],
        isFindingBuds: Bool = false,
        updatedAt: Date = Date()
    ) {
        self.deviceName = deviceName
        self.isConnected = isConnected
        self.isPreview = isPreview
        self.leftBattery = leftBattery
        self.rightBattery = rightBattery
        self.caseBattery = caseBattery
        self.leftCharging = leftCharging
        self.rightCharging = rightCharging
        self.caseCharging = caseCharging
        self.noiseMode = noiseMode
        self.ancLevel = ancLevel
        self.ancCycleMask = ancCycleMask
        self.gameMode = gameMode
        self.spatialAudio = spatialAudio
        self.multipointEnabled = multipointEnabled
        self.connectedDevices = connectedDevices
        self.isFindingBuds = isFindingBuds
        self.updatedAt = updatedAt
    }

    public init(from state: Air6ProState, now: Date = Date()) {
        self.init(
            deviceName: state.deviceName,
            isConnected: state.connectionStatus == .connected,
            isPreview: state.connectionStatus == .preview,
            leftBattery: state.battery.left,
            rightBattery: state.battery.right,
            caseBattery: state.battery.caseLevel,
            leftCharging: state.battery.leftCharging,
            rightCharging: state.battery.rightCharging,
            caseCharging: state.battery.caseCharging,
            noiseMode: state.noiseMode,
            ancLevel: state.ancLevel,
            ancCycleMask: state.ancCycleMask,
            gameMode: state.gameMode,
            spatialAudio: state.spatialAudio,
            multipointEnabled: state.multipointEnabled,
            connectedDevices: state.multipointDevices,
            isFindingBuds: state.isFindingBuds,
            updatedAt: state.lastSyncedAt ?? now
        )
    }

    public static var placeholder: SharedBudsSnapshot {
        SharedBudsSnapshot(from: .previewSample())
    }
}

public enum PendingBudsAction: Codable, Equatable, Sendable {
    case setNoiseMode(NoiseMode)
    case cycleNoiseMode
    case setAncLevel(AncLevel)
    case setGameMode(Bool)
    case toggleGameMode
    case toggleFindBuds
    case setFindBuds(Bool)
    case refreshState
}

public struct PendingBudsCommand: Codable, Equatable, Sendable {
    public let id: UUID
    public let action: PendingBudsAction
    public let createdAt: Date

    public init(id: UUID = UUID(), action: PendingBudsAction, createdAt: Date = Date()) {
        self.id = id
        self.action = action
        self.createdAt = createdAt
    }
}

public enum Air6ProDeepLink: Equatable, Sendable {
    case home
    case audio
    case gestures
    case findBuds
    case setNoiseMode(NoiseMode)
    case cycleNoiseMode
    case toggleGameMode

    public init?(url: URL) {
        guard url.scheme?.lowercased() == "air6pro" else { return nil }
        let host = (url.host ?? "").lowercased()
        switch host {
        case "home", "": self = .home
        case "sound", "audio", "eq": self = .audio
        case "gestures", "touch": self = .gestures
        case "find", "findbuds": self = .findBuds
        case "anc": self = .setNoiseMode(.anc)
        case "transparency": self = .setNoiseMode(.transparency)
        case "off": self = .setNoiseMode(.off)
        case "cycle": self = .cycleNoiseMode
        case "game": self = .toggleGameMode
        default: return nil
        }
    }
}

public final class Air6ProSharedStore: @unchecked Sendable {
    private let defaults: UserDefaults

    public init(suiteName: String = Air6ProAppGroup.suiteName) {
        self.defaults = UserDefaults(suiteName: suiteName) ?? .standard
    }

    public init(userDefaults: UserDefaults) {
        self.defaults = userDefaults
    }

    public func saveSnapshot(_ snapshot: SharedBudsSnapshot) {
        if let data = try? JSONEncoder().encode(snapshot) {
            defaults.set(data, forKey: Air6ProAppGroup.snapshotKey)
        }
    }

    public func loadSnapshot() -> SharedBudsSnapshot? {
        guard let data = defaults.data(forKey: Air6ProAppGroup.snapshotKey) else { return nil }
        return try? JSONDecoder().decode(SharedBudsSnapshot.self, from: data)
    }

    public func enqueueCommand(_ action: PendingBudsAction) -> PendingBudsCommand {
        let cmd = PendingBudsCommand(action: action)
        if let data = try? JSONEncoder().encode(cmd) {
            defaults.set(data, forKey: Air6ProAppGroup.pendingCommandKey)
        }
        return cmd
    }

    public func consumePendingCommand(maxAge: TimeInterval = 45) -> PendingBudsCommand? {
        guard let data = defaults.data(forKey: Air6ProAppGroup.pendingCommandKey),
              let cmd = try? JSONDecoder().decode(PendingBudsCommand.self, from: data) else {
            return nil
        }
        defaults.removeObject(forKey: Air6ProAppGroup.pendingCommandKey)
        guard Date().timeIntervalSince(cmd.createdAt) <= maxAge else {
            return nil
        }
        return cmd
    }

    /// Optimistically applies a widget/Control Center action to the stored snapshot so
    /// WidgetKit renders the updated state immediately while the BLE session commits it.
    @discardableResult
    public func applyOptimisticUpdate(for action: PendingBudsAction) -> SharedBudsSnapshot {
        var snapshot = loadSnapshot() ?? SharedBudsSnapshot()
        switch action {
        case .setNoiseMode(let mode):
            snapshot.noiseMode = mode
        case .cycleNoiseMode:
            snapshot.noiseMode = snapshot.noiseMode.nextInCycle(mask: snapshot.ancCycleMask)
        case .setAncLevel(let level):
            snapshot.noiseMode = .anc
            snapshot.ancLevel = level
        case .setGameMode(let enabled):
            snapshot.gameMode = enabled
        case .toggleGameMode:
            snapshot.gameMode.toggle()
        case .toggleFindBuds:
            snapshot.isFindingBuds.toggle()
        case .setFindBuds(let active):
            snapshot.isFindingBuds = active
        case .refreshState:
            break
        }
        snapshot.updatedAt = Date()
        saveSnapshot(snapshot)
        return snapshot
    }
}
