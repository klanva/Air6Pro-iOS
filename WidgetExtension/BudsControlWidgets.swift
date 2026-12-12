import WidgetKit
import SwiftUI
import AppIntents
import BudsCore

// MARK: - Native iOS 18/26/27 Control Center Tiles («Шторка»)
// Place right next to the iOS Volume Slider in Control Center for 1-tap Air 6 Pro control!

@available(iOS 18.0, *)
struct AncToggleValueProvider: ControlValueProvider {
    var previewValue: Bool { true }

    func currentValue() async throws -> Bool {
        let snap = Air6ProSharedStore().loadSnapshot()
        return snap?.noiseMode == .anc
    }
}

@available(iOS 18.0, *)
struct AncDirectControlWidget: ControlWidget {
    static let kind = "com.andrewbpc.air6pro.control.anc_toggle"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: AncToggleValueProvider()) { isAncActive in
            ControlWidgetToggle(
                "Шумодав Air 6 Pro",
                isOn: isAncActive,
                action: SetAncToggleControlIntent()
            ) { isOn in
                Label(
                    isOn ? "Шумодав" : "Прозрачность",
                    systemImage: isOn ? "speaker.slash.fill" : "waveform"
                )
            }
        }
        .displayName("Шумодав Air 6 Pro")
        .description("Быстрый переключатель Шумоподавление ↔ Прозрачность прямо в шторке.")
    }
}

@available(iOS 18.0, *)
struct NoiseModeCycleValueProvider: ControlValueProvider {
    var previewValue: NoiseMode { .anc }

    func currentValue() async throws -> NoiseMode {
        Air6ProSharedStore().loadSnapshot()?.noiseMode ?? .anc
    }
}

@available(iOS 18.0, *)
struct CycleNoiseControlWidget: ControlWidget {
    static let kind = "com.andrewbpc.air6pro.control.anc_cycle"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: NoiseModeCycleValueProvider()) { mode in
            ControlWidgetButton(action: CycleNoiseModeWidgetIntent()) {
                Label(mode.shortTitle, systemImage: mode.compactSymbolName)
            }
        }
        .displayName("Цикл шумодава Air 6 Pro")
        .description("Меняет режимы по кругу: Шумодав → Прозрачность → Выкл.")
    }
}

@available(iOS 18.0, *)
struct GameModeValueProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        Air6ProSharedStore().loadSnapshot()?.gameMode ?? false
    }
}

@available(iOS 18.0, *)
struct ToggleGameModeControlWidget: ControlWidget {
    static let kind = "com.andrewbpc.air6pro.control.game_mode"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: GameModeValueProvider()) { isOn in
            ControlWidgetToggle(
                "Игровой режим",
                isOn: isOn,
                action: ToggleGameModeControlIntent()
            ) { enabled in
                Label(
                    enabled ? "Игровой: Вкл" : "Игровой режим",
                    systemImage: "gamecontroller.fill"
                )
            }
        }
        .displayName("Игровой режим Air 6 Pro")
        .description("Низкая задержка звука 55 мс в Пункте управления.")
    }
}

@available(iOS 18.0, *)
struct FindBudsValueProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        Air6ProSharedStore().loadSnapshot()?.isFindingBuds ?? false
    }
}

@available(iOS 18.0, *)
struct FindBudsControlWidget: ControlWidget {
    static let kind = "com.andrewbpc.air6pro.control.find_buds"

    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: Self.kind, provider: FindBudsValueProvider()) { isRinging in
            ControlWidgetButton(action: ToggleFindBudsWidgetIntent()) {
                Label(
                    isRinging ? "Стоп сигнал" : "Найти Air 6 Pro",
                    systemImage: "dot.radiowaves.left.and.right"
                )
            }
        }
        .displayName("Найти Air 6 Pro")
        .description("Запускает или останавливает звуковой поиск наушников.")
    }
}
