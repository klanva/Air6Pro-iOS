import Foundation
import CoreFoundation
import AppIntents
import WidgetKit
import BudsCore

// MARK: - Darwin Cross-Process Relay Helper

enum WidgetCommandRelay {
    static func dispatch(_ action: PendingBudsAction) {
        let store = Air6ProSharedStore()
        _ = store.enqueueCommand(action)
        _ = store.applyOptimisticUpdate(for: action)

        // Wake background BLE central session inside main app if alive
        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let name = CFNotificationName(Air6ProAppGroup.darwinCommandNotification as CFString)
        CFNotificationCenterPostNotification(center, name, nil, nil, true)

        WidgetCenter.shared.reloadAllTimelines()
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
    }
}

// MARK: - Interactive Home Screen & Control Center Intents

struct SetNoiseModeWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "Режим шумоподавления Air 6 Pro"
    static let description = IntentDescription("Переключает режим шумоподавления Realme Buds Air 6 Pro.")
    static let openAppWhenRun = false

    @Parameter(title: "Режим")
    var modeRaw: String

    init() {
        self.modeRaw = NoiseMode.anc.rawValue
    }

    init(mode: NoiseMode) {
        self.modeRaw = mode.rawValue
    }

    func perform() async throws -> some IntentResult {
        let mode = NoiseMode(rawValue: modeRaw) ?? .anc
        WidgetCommandRelay.dispatch(.setNoiseMode(mode))
        return .result()
    }
}

struct CycleNoiseModeWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "Сменить шумодав Air 6 Pro"
    static let description = IntentDescription("Переключает по кругу Шумоподавление, Прозрачность и Выкл.")
    static let openAppWhenRun = false

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetCommandRelay.dispatch(.cycleNoiseMode)
        return .result()
    }
}

@available(iOS 18.0, *)
struct SetAncToggleControlIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Шумоподавление Air 6 Pro"
    static let description = IntentDescription("Включает шумоподавление или переключает в режим прозрачности.")
    static let openAppWhenRun = false

    @Parameter(title: "Шумоподавление")
    var value: Bool

    init() {
        self.value = true
    }

    init(value: Bool) {
        self.value = value
    }

    func perform() async throws -> some IntentResult {
        WidgetCommandRelay.dispatch(.setNoiseMode(value ? .anc : .transparency))
        return .result()
    }
}

@available(iOS 18.0, *)
struct ToggleGameModeControlIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Игровой режим Air 6 Pro"
    static let description = IntentDescription("Включает или выключает режим низкой задержки.")
    static let openAppWhenRun = false

    @Parameter(title: "Игровой режим")
    var value: Bool

    init() {
        self.value = false
    }

    init(value: Bool) {
        self.value = value
    }

    func perform() async throws -> some IntentResult {
        WidgetCommandRelay.dispatch(.setGameMode(value))
        return .result()
    }
}

struct ToggleFindBudsWidgetIntent: AppIntent {
    static let title: LocalizedStringResource = "Найти Air 6 Pro"
    static let description = IntentDescription("Запускает или останавливает звуковой сигнал поиска наушников.")
    static let openAppWhenRun = false

    init() {}

    func perform() async throws -> some IntentResult {
        WidgetCommandRelay.dispatch(.toggleFindBuds)
        return .result()
    }
}
