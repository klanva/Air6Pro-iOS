import Foundation
import Observation
#if canImport(CoreHaptics)
import CoreHaptics
#endif
#if canImport(UIKit)
import UIKit
#endif

public enum BudsHapticsProfile: String, CaseIterable, Identifiable, Sendable {
    case crisp
    case soft
    case system

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .crisp: return "Чёткий"
        case .soft: return "Мягкий"
        case .system: return "Системный"
        }
    }
}

@Observable
@MainActor
public final class BudsPreferences {
    private let defaults = UserDefaults.standard

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: "air6pro.haptics.enabled") }
    }

    public var hapticsProfile: BudsHapticsProfile {
        didSet { defaults.set(hapticsProfile.rawValue, forKey: "air6pro.haptics.profile") }
    }

    public var hapticsIntensity: Double {
        didSet { defaults.set(hapticsIntensity, forKey: "air6pro.haptics.intensity") }
    }

    public var preferredAncWireProfileRaw: String {
        didSet { defaults.set(preferredAncWireProfileRaw, forKey: "air6pro.protocol.anc_profile") }
    }

    public var lastPeripheralUUID: String? {
        didSet { defaults.set(lastPeripheralUUID, forKey: "air6pro.ble.last_uuid") }
    }

    public var autoLiveActivity: Bool {
        didSet { defaults.set(autoLiveActivity, forKey: "air6pro.live_activity.auto") }
    }

    public var notifyBatteryAlerts: Bool {
        didSet { defaults.set(notifyBatteryAlerts, forKey: "air6pro.notifications.battery") }
    }

    public init() {
        self.hapticsEnabled = defaults.object(forKey: "air6pro.haptics.enabled") as? Bool ?? true
        let rawProfile = defaults.string(forKey: "air6pro.haptics.profile") ?? BudsHapticsProfile.crisp.rawValue
        self.hapticsProfile = BudsHapticsProfile(rawValue: rawProfile) ?? .crisp
        let savedIntensity = defaults.object(forKey: "air6pro.haptics.intensity") as? Double ?? 0.85
        self.hapticsIntensity = min(1.0, max(0.3, savedIntensity))
        self.preferredAncWireProfileRaw = defaults.string(forKey: "air6pro.protocol.anc_profile") ?? "auto"
        self.lastPeripheralUUID = defaults.string(forKey: "air6pro.ble.last_uuid")
        self.autoLiveActivity = defaults.object(forKey: "air6pro.live_activity.auto") as? Bool ?? true
        self.notifyBatteryAlerts = defaults.object(forKey: "air6pro.notifications.battery") as? Bool ?? true
    }
}

public enum BudsHapticEvent: Sendable {
    case tap
    case ancSwitch
    case transparencySwitch
    case modeOffSwitch
    case ancDepthTick
    case sliderDetent
    case toggleOn
    case toggleOff
    case connected
    case findPing
    case copySuccess
    case warning
    case error
}

@MainActor
public final class HapticsManager {
    private let prefs: BudsPreferences

#if canImport(CoreHaptics)
    private var engine: CHHapticEngine?
    private var engineNeedsStart = true
    private var foregroundObserver: NSObjectProtocol?
#endif
#if canImport(UIKit)
    private let selectionGen = UISelectionFeedbackGenerator()
    private let notificationGen = UINotificationFeedbackGenerator()
    private let lightImpactGen = UIImpactFeedbackGenerator(style: .light)
    private let mediumImpactGen = UIImpactFeedbackGenerator(style: .medium)
    private let rigidImpactGen = UIImpactFeedbackGenerator(style: .rigid)
    private let softImpactGen = UIImpactFeedbackGenerator(style: .soft)
#endif

    public init(prefs: BudsPreferences) {
        self.prefs = prefs
#if canImport(CoreHaptics) && canImport(UIKit)
        setupEngineIfSupported()
        foregroundObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.willEnterForegroundNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.engineNeedsStart = true
            }
        }
#endif
    }

    deinit {
#if canImport(CoreHaptics)
        if let observer = foregroundObserver {
            NotificationCenter.default.removeObserver(observer)
        }
#endif
    }

    public func trigger(_ event: BudsHapticEvent) {
        guard prefs.hapticsEnabled else { return }

#if canImport(CoreHaptics)
        if prefs.hapticsProfile != .system,
           CHHapticEngine.capabilitiesForHardware().supportsHaptics,
           playCoreHaptic(event) {
            return
        }
#endif
        playUIKitFallback(event)
    }

#if canImport(CoreHaptics)
    private func setupEngineIfSupported() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let created = try CHHapticEngine()
            created.isAutoShutdownEnabled = true
            created.stoppedHandler = { [weak self] _ in
                Task { @MainActor in self?.engineNeedsStart = true }
            }
            created.resetHandler = { [weak self] in
                Task { @MainActor in self?.engineNeedsStart = true }
            }
            engine = created
            engineNeedsStart = true
        } catch {
            engine = nil
        }
    }

    private func ensureEngineStarted() -> CHHapticEngine? {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return nil }
        if engine == nil { setupEngineIfSupported() }
        guard let engine else { return nil }
        if engineNeedsStart {
            do {
                try engine.start()
                engineNeedsStart = false
            } catch {
                return nil
            }
        }
        return engine
    }

    private func playCoreHaptic(_ event: BudsHapticEvent) -> Bool {
        guard let activeEngine = ensureEngineStarted() else { return false }
        let events = buildEvents(for: event)
        guard !events.isEmpty else { return false }
        do {
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try activeEngine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            engineNeedsStart = true
            return false
        }
    }

    private func buildEvents(for event: BudsHapticEvent) -> [CHHapticEvent] {
        let scale = Float(min(1.0, max(0.30, prefs.hapticsIntensity)))
        let bias: Float = prefs.hapticsProfile == .crisp ? 0.16 : -0.20

        func clamp(_ v: Float) -> Float { min(1.0, max(0.05, v)) }

        func transient(_ t: TimeInterval, _ i: Float, _ s: Float) -> CHHapticEvent {
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: clamp(i * scale)),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: clamp(s + bias))
                ],
                relativeTime: t
            )
        }

        func continuous(_ t: TimeInterval, _ d: TimeInterval, _ i: Float, _ s: Float) -> CHHapticEvent {
            CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: clamp(i * scale)),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: clamp(s + bias))
                ],
                relativeTime: t,
                duration: d
            )
        }

        switch event {
        case .tap:
            return [transient(0.0, 0.50, 0.65)]
        case .ancSwitch:
            // Deep sealed AirPods-style ANC lock thump
            return [
                transient(0.0, 0.72, 0.40),
                continuous(0.02, 0.085, 0.42, 0.25)
            ]
        case .transparencySwitch:
            // Airy bright dual tick
            return [
                transient(0.0, 0.52, 0.75),
                transient(0.055, 0.76, 0.92)
            ]
        case .modeOffSwitch:
            return [transient(0.0, 0.55, 0.50)]
        case .ancDepthTick, .sliderDetent:
            return [transient(0.0, 0.40, 0.85)]
        case .toggleOn:
            return [
                transient(0.0, 0.48, 0.55),
                transient(0.045, 0.78, 0.82)
            ]
        case .toggleOff:
            return [
                transient(0.0, 0.60, 0.55),
                transient(0.045, 0.34, 0.32)
            ]
        case .connected:
            return [
                transient(0.0, 0.55, 0.55),
                transient(0.075, 0.85, 0.82)
            ]
        case .findPing:
            return [
                transient(0.0, 0.88, 0.85),
                transient(0.11, 0.65, 0.70)
            ]
        case .copySuccess:
            return [
                transient(0.0, 0.60, 0.80),
                transient(0.04, 0.72, 0.86)
            ]
        case .warning:
            return [
                transient(0.0, 0.80, 0.45),
                transient(0.11, 0.74, 0.40)
            ]
        case .error:
            return [
                transient(0.0, 0.90, 0.35),
                transient(0.08, 0.84, 0.30),
                transient(0.17, 0.70, 0.25)
            ]
        }
    }
#endif

    private func playUIKitFallback(_ event: BudsHapticEvent) {
#if canImport(UIKit)
        switch event {
        case .tap, .ancDepthTick, .sliderDetent, .modeOffSwitch:
            selectionGen.selectionChanged()
        case .ancSwitch:
            softImpactGen.impactOccurred(intensity: 0.85)
        case .transparencySwitch, .toggleOn:
            rigidImpactGen.impactOccurred(intensity: 0.75)
        case .toggleOff:
            lightImpactGen.impactOccurred(intensity: 0.65)
        case .connected, .copySuccess:
            notificationGen.notificationOccurred(.success)
        case .findPing:
            mediumImpactGen.impactOccurred(intensity: 0.90)
        case .warning:
            notificationGen.notificationOccurred(.warning)
        case .error:
            notificationGen.notificationOccurred(.error)
        }
#endif
    }
}
