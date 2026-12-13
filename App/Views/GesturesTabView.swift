import SwiftUI
import BudsCore

struct GesturesTabView: View {
    @Bindable var viewModel: Air6ProViewModel
    @State private var selectedSide: TouchSide = .left
    @Environment(\.sheetMorphNamespace) private var morphNamespace

    private var state: Air6ProState { viewModel.state }
    private var controlsEnabled: Bool { state.connectionStatus.isInteractive }
    private var cycleMask: AncCycleMask { AncCycleMask(rawValue: state.ancCycleMask) }

    var body: some View {
        NavigationStack {
            List {
                // 1. Earbud Side Switcher (Native Draggable Liquid Glass Segmented Lens)
                Section {
                    Picker("Наушник", selection: $selectedSide) {
                        Text("Левый").tag(TouchSide.left)
                        Text("Правый").tag(TouchSide.right)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: selectedSide) { _, _ in
                        viewModel.haptics.trigger(.ancDepthTick)
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                }

                // 2. Touch Actions for Selected Earbud (Apple Settings -> AirPods layout)
                Section {
                    ForEach(TouchGesture.allCases) { gesture in
                        gesturePickerRow(for: gesture)
                    }
                } header: {
                    Text(selectedSide == .left ? "Левый наушник" : "Правый наушник")
                } footer: {
                    Text("Изменения применяются сразу на всех подключённых устройствах.")
                }

                // 3. Noise Control Cycle on Hold (Applies to Both Earbuds)
                Section {
                    cycleModeRow(
                        mode: .anc,
                        title: "Шумоподавление",
                        subtitle: "Блокирует внешний шум",
                        symbol: "speaker.slash.fill"
                    )
                    cycleModeRow(
                        mode: .transparency,
                        title: "Прозрачность",
                        subtitle: "Пропускает голоса и окружение",
                        symbol: "waveform"
                    )
                    cycleModeRow(
                        mode: .off,
                        title: "Выкл",
                        subtitle: "Обычный режим, максимальная автономность",
                        symbol: "earbuds"
                    )
                } header: {
                    Text("Режимы при удержании (оба наушника)")
                } footer: {
                    Text("Выберите минимум 2 режима для переключения удержанием и в Пункте управления.")
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Жесты")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        viewModel.haptics.trigger(.tap)
                        viewModel.isSettingsPresented = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .adaptiveZoomTransitionSource("settings-sheet", in: morphNamespace)
                }
            }
        }
    }

    private func gesturePickerRow(for gesture: TouchGesture) -> some View {
        let binding = Binding<TouchAction>(
            get: {
                let pair = viewModel.state.touchBindings[gesture] ?? TouchBindingPair(left: .off, right: .off)
                return pair.action(for: selectedSide).normalizedForPicker
            },
            set: { newAction in
                viewModel.setTouchAction(side: selectedSide, gesture: gesture, action: newAction)
            }
        )

        return Picker(selection: binding) {
            ForEach(TouchAction.pickerOptions) { action in
                Text(shortActionTitle(action))
                    .tag(action)
            }
        } label: {
            Label(shortGestureTitle(gesture), systemImage: gesture.symbolName)
        }
        .disabled(!controlsEnabled)
    }

    private func shortGestureTitle(_ gesture: TouchGesture) -> String {
        switch gesture {
        case .doubleTap: return "2 касания"
        case .tripleTap: return "3 касания"
        case .hold: return "Удержание"
        }
    }

    private func shortActionTitle(_ action: TouchAction) -> String {
        switch action {
        case .playPause: return "Пауза / Плей"
        case .voiceAssistant, .voiceAssistantRealme: return "Siri"
        case .previous: return "Назад"
        case .next: return "Вперёд"
        case .noiseControl: return "Шумодав"
        case .volumeUp: return "Громче"
        case .volumeDown: return "Тише"
        case .gameMode: return "Игровой режим"
        case .off: return "Выкл"
        }
    }

    private func cycleModeRow(mode: NoiseMode, title: String, subtitle: String, symbol: String) -> some View {
        let isIncluded = cycleMask.contains(AncCycleMask(rawValue: mode.cycleBit))
        let isLockedMinimum = isIncluded && cycleMask.activeCount <= 2

        return Button {
            viewModel.toggleAncCycleMode(mode)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.body.weight(.medium))
                    .foregroundStyle(isIncluded ? Color.accentColor : Color.secondary)
                    .frame(width: 26)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(Color(.label))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(Color(.secondaryLabel))
                }

                Spacer()

                if isIncluded {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(isLockedMinimum ? Color.secondary : Color.accentColor)
                }
            }
            .contentShape(Rectangle())
        }
        .tint(.primary)
        .disabled(!controlsEnabled)
    }
}
