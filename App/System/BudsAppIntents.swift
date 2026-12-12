import Foundation
import AppIntents
import WidgetKit
import BudsCore

// MARK: - Siri, Shortcuts, Action Button & iPhone Back Tap Intents

public enum NoiseModeAppEnum: String, AppEnum {
    case anc
    case transparency
    case off

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Режим шумоподавления")

    public static let caseDisplayRepresentations: [NoiseModeAppEnum: DisplayRepresentation] = [
        .anc: DisplayRepresentation(title: "Шумоподавление", image: .init(systemName: "speaker.slash.fill")),
        .transparency: DisplayRepresentation(title: "Прозрачность", image: .init(systemName: "waveform")),
        .off: DisplayRepresentation(title: "Выкл", image: .init(systemName: "earbuds"))
    ]

    public var coreMode: NoiseMode {
        switch self {
        case .anc: return .anc
        case .transparency: return .transparency
        case .off: return .off
        }
    }
}

public enum AncLevelAppEnum: String, AppEnum {
    case dynamic
    case high
    case normal
    case low

    public static let typeDisplayRepresentation = TypeDisplayRepresentation(name: "Уровень шумоподавления")

    public static let caseDisplayRepresentations: [AncLevelAppEnum: DisplayRepresentation] = [
        .dynamic: DisplayRepresentation(title: "Умный"),
        .high: DisplayRepresentation(title: "Макс (50 дБ)"),
        .normal: DisplayRepresentation(title: "Средний"),
        .low: DisplayRepresentation(title: "Мягкий")
    ]

    public var coreLevel: AncLevel {
        switch self {
        case .dynamic: return .dynamic
        case .high: return .high
        case .normal: return .normal
        case .low: return .low
        }
    }
}

public struct SetNoiseModeAppIntent: AppIntent {
    public static let title: LocalizedStringResource = "Включить режим Air 6 Pro"
    public static let description = IntentDescription("Переключает шумоподавление, прозрачность или обычный режим на Realme Buds Air 6 Pro.")
    public static let openAppWhenRun = false

    @Parameter(title: "Режим")
    public var mode: NoiseModeAppEnum

    public init() {
        self.mode = .anc
    }

    public init(mode: NoiseModeAppEnum) {
        self.mode = mode
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let vm = Air6ProViewModel.shared
        vm.setNoiseMode(mode.coreMode)
        return .result(dialog: "Режим Air 6 Pro: \(mode.coreMode.title)")
    }
}

public struct CycleNoiseModeAppIntent: AppIntent {
    public static let title: LocalizedStringResource = "Переключить шумоподавление Air 6 Pro"
    public static let description = IntentDescription("По кругу переключает шумоподавление, прозрачность и выкл. Идеально для двойного касания задней панели iPhone.")
    public static let openAppWhenRun = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let vm = Air6ProViewModel.shared
        let next = vm.cycleNoiseMode()
        return .result(dialog: "Включён режим: \(next.title)")
    }
}

public struct SetAncLevelAppIntent: AppIntent {
    public static let title: LocalizedStringResource = "Глубина шумоподавления Air 6 Pro"
    public static let description = IntentDescription("Выбирает уровень ANC: Умный, Макс, Средний или Мягкий.")
    public static let openAppWhenRun = false

    @Parameter(title: "Уровень")
    public var level: AncLevelAppEnum

    public init() {
        self.level = .dynamic
    }

    public init(level: AncLevelAppEnum) {
        self.level = level
    }

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let vm = Air6ProViewModel.shared
        vm.setAncLevel(level.coreLevel)
        return .result(dialog: "Шумоподавление: \(level.coreLevel.title)")
    }
}

public struct ToggleGameModeAppIntent: AppIntent {
    public static let title: LocalizedStringResource = "Игровой режим Air 6 Pro"
    public static let description = IntentDescription("Включает или выключает режим низкой задержки на Realme Buds Air 6 Pro.")
    public static let openAppWhenRun = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let vm = Air6ProViewModel.shared
        let next = !vm.state.gameMode
        vm.setGameMode(next)
        return .result(dialog: next ? "Игровой режим включён" : "Игровой режим выключен")
    }
}

public struct ToggleFindBudsAppIntent: AppIntent {
    public static let title: LocalizedStringResource = "Найти Air 6 Pro"
    public static let description = IntentDescription("Запускает или останавливает звуковой сигнал поиска наушников.")
    public static let openAppWhenRun = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let vm = Air6ProViewModel.shared
        vm.toggleFindBuds()
        return .result(dialog: vm.state.isFindingBuds ? "Запущен сигнал поиска Air 6 Pro" : "Сигнал поиска остановлен")
    }
}

public struct CheckBudsBatteryAppIntent: AppIntent {
    public static let title: LocalizedStringResource = "Заряд Air 6 Pro"
    public static let description = IntentDescription("Озвучивает текущий заряд левого, правого наушника и кейса Realme Buds Air 6 Pro.")
    public static let openAppWhenRun = false

    public init() {}

    @MainActor
    public func perform() async throws -> some IntentResult & ProvidesDialog {
        let state = Air6ProViewModel.shared.state
        let b = state.battery
        guard b.hasAnyValue else {
            return .result(dialog: "Наушники Realme Buds Air 6 Pro сейчас не подключены.")
        }
        var parts: [String] = []
        if let l = b.left { parts.append("левый \(l)%") }
        if let r = b.right { parts.append("правый \(r)%") }
        if let c = b.caseLevel { parts.append("кейс \(c)%") }
        return .result(dialog: "Заряд Air 6 Pro: \(parts.joined(separator: ", ")).")
    }
}

public struct Air6ProShortcuts: AppShortcutsProvider {
    public static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CycleNoiseModeAppIntent(),
            phrases: [
                "Переключи шумоподавление в \(.applicationName)",
                "Смени режим шумодава в \(.applicationName)"
            ],
            shortTitle: "Сменить шумодав",
            systemImageName: "earbuds"
        )
        AppShortcut(
            intent: SetNoiseModeAppIntent(mode: .anc),
            phrases: [
                "Включи шумоподавление в \(.applicationName)",
                "Шумодав в \(.applicationName)"
            ],
            shortTitle: "Шумоподавление",
            systemImageName: "speaker.slash.fill"
        )
        AppShortcut(
            intent: SetNoiseModeAppIntent(mode: .transparency),
            phrases: [
                "Включи прозрачность в \(.applicationName)"
            ],
            shortTitle: "Прозрачность",
            systemImageName: "waveform"
        )
        AppShortcut(
            intent: CheckBudsBatteryAppIntent(),
            phrases: [
                "Сколько заряда в \(.applicationName)",
                "Заряд наушников \(.applicationName)"
            ],
            shortTitle: "Заряд наушников",
            systemImageName: "battery.100"
        )
        AppShortcut(
            intent: ToggleFindBudsAppIntent(),
            phrases: [
                "Найди наушники в \(.applicationName)"
            ],
            shortTitle: "Найти наушники",
            systemImageName: "dot.radiowaves.left.and.right"
        )
    }
}
