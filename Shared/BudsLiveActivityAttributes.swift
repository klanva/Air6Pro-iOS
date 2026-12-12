import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif
import BudsCore

#if canImport(ActivityKit)
@available(iOS 16.2, *)
public struct Air6ProActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable, Sendable {
        public var leftBattery: Int?
        public var rightBattery: Int?
        public var caseBattery: Int?
        public var leftCharging: Bool
        public var rightCharging: Bool
        public var caseCharging: Bool
        public var noiseMode: NoiseMode
        public var ancLevel: AncLevel
        public var connectedDeviceCount: Int
        public var isConnected: Bool
        public var isPreview: Bool
        public var isFindingBuds: Bool

        public init(
            leftBattery: Int? = nil,
            rightBattery: Int? = nil,
            caseBattery: Int? = nil,
            leftCharging: Bool = false,
            rightCharging: Bool = false,
            caseCharging: Bool = false,
            noiseMode: NoiseMode = .anc,
            ancLevel: AncLevel = .dynamic,
            connectedDeviceCount: Int = 1,
            isConnected: Bool = true,
            isPreview: Bool = false,
            isFindingBuds: Bool = false
        ) {
            self.leftBattery = leftBattery
            self.rightBattery = rightBattery
            self.caseBattery = caseBattery
            self.leftCharging = leftCharging
            self.rightCharging = rightCharging
            self.caseCharging = caseCharging
            self.noiseMode = noiseMode
            self.ancLevel = ancLevel
            self.connectedDeviceCount = connectedDeviceCount
            self.isConnected = isConnected
            self.isPreview = isPreview
            self.isFindingBuds = isFindingBuds
        }

        public init(from state: Air6ProState) {
            self.init(
                leftBattery: state.battery.left,
                rightBattery: state.battery.right,
                caseBattery: state.battery.caseLevel,
                leftCharging: state.battery.leftCharging,
                rightCharging: state.battery.rightCharging,
                caseCharging: state.battery.caseCharging,
                noiseMode: state.noiseMode,
                ancLevel: state.ancLevel,
                connectedDeviceCount: state.connectedMultipointCount,
                isConnected: state.connectionStatus == .connected,
                isPreview: state.connectionStatus == .preview,
                isFindingBuds: state.isFindingBuds
            )
        }
    }

    public let deviceName: String

    public init(deviceName: String = "realme Buds Air 6 Pro") {
        self.deviceName = deviceName
    }
}
#endif
