import SwiftUI
import Charts
import BudsCore

struct AudioTabView: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.sheetMorphNamespace) private var morphNamespace

    private var state: Air6ProState { viewModel.state }
    private var controlsEnabled: Bool { state.connectionStatus.isInteractive }

    private var eqPresetBinding: Binding<EqPreset> {
        Binding(
            get: { viewModel.state.eqPreset },
            set: { viewModel.setEqPreset($0) }
        )
    }

    private var spatialBinding: Binding<Bool> {
        Binding(get: { viewModel.state.spatialAudio }, set: { viewModel.setSpatialAudio($0) })
    }

    private var gameModeBinding: Binding<Bool> {
        Binding(get: { viewModel.state.gameMode }, set: { viewModel.setGameMode($0) })
    }

    private var autoVolumeBinding: Binding<Bool> {
        Binding(get: { viewModel.state.autoVolume }, set: { viewModel.setAutoVolume($0) })
    }

    private var wearDetectBinding: Binding<Bool> {
        Binding(get: { viewModel.state.wearDetection }, set: { viewModel.setWearDetection($0) })
    }

    private var vocalEnhanceBinding: Binding<Bool> {
        Binding(get: { viewModel.state.vocalEnhance }, set: { viewModel.setVocalEnhance($0) })
    }

    private var ldacBinding: Binding<Bool> {
        Binding(get: { viewModel.state.ldacEnabled }, set: { viewModel.setLdacEnabled($0) })
    }

    var body: some View {
        NavigationStack {
            List {
                // 1. Apple Music-Style EQ Curve Visualizer + Preset Picker
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(alignment: .center, spacing: 10) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(state.eqPreset.title)
                                    .font(.headline)
                                Text(state.eqPreset.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            HStack(spacing: 5) {
                                Image(systemName: state.eqPreset.symbolName)
                                    .font(.caption.weight(.semibold))
                                Text(eqPeakBadge)
                                    .font(.caption.monospacedDigit().weight(.semibold))
                                    .contentTransition(.numericText())
                            }
                            .foregroundStyle(.tint)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.accentColor.opacity(0.11), in: Capsule())
                        }

                        eqChart
                            .frame(height: 126)

                        Picker("Пресет эквалайзера", selection: eqPresetBinding) {
                            ForEach(EqPreset.allCases) { preset in
                                Text(shortEqTitle(preset)).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(!controlsEnabled)
                    }
                    .padding(.vertical, 6)
                } header: {
                    Text("Эквалайзер Air 6 Pro")
                }

                // 2. Spatial, Game & Adaptive Audio
                Section {
                    Toggle(isOn: spatialBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Пространственное аудио")
                                Text("Объёмная 360° сцена для кино и музыки")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "person.spatialaudio.fill")
                                .foregroundStyle(.purple)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: gameModeBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Игровой режим")
                                Text("Сверхнизкая задержка звука 55 мс")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "gamecontroller.fill")
                                .foregroundStyle(.indigo)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: autoVolumeBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Адаптивная громкость")
                                Text("Плавная подстройка уровня под окружающий шум")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(.teal)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: vocalEnhanceBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Усиление голоса")
                                Text("Чётче выделяет речь в подкастах и звонках")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "waveform.and.mic")
                                .foregroundStyle(.orange)
                        }
                    }
                    .disabled(!controlsEnabled)
                } header: {
                    Text("Звуковые функции")
                }

                // 3. Smart Sensors & Codec Flag
                Section {
                    Toggle(isOn: wearDetectBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Датчик уха")
                                Text("Автопауза при снятии наушника и возврат в ухо")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "ear.badge.checkmark")
                                .foregroundStyle(.green)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: ldacBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Режим LDAC в прошивке")
                                Text("Для второго Android/ПК устройства по Multipoint")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "hifispeaker.2.fill")
                                .foregroundStyle(.blue)
                        }
                    }
                    .disabled(!controlsEnabled)
                } header: {
                    Text("Датчики и кодек")
                } footer: {
                    Text("iPhone передаёт звук по AAC. Флаг LDAC сохраняется внутри памяти Realme Buds Air 6 Pro и используется при работе со вторым устройством (Android / ПК).")
                }
            }
            .listStyle(.insetGrouped)
            .adaptiveSoftScrollEdge(.vertical)
            .navigationTitle("Звук")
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

    private var eqPeakBadge: String {
        let peak = state.eqPreset.previewCurve.map(\.gain).max() ?? 0
        let formatted = String(format: "%.1f", peak).replacingOccurrences(of: ".", with: ",")
        return peak > 0 ? "+\(formatted) дБ" : "\(formatted) дБ"
    }

    private func cleanBandLabel(_ raw: String) -> String {
        raw.replacingOccurrences(of: " Гц", with: "")
            .replacingOccurrences(of: " кГц", with: "k")
            .replacingOccurrences(of: " к", with: "k")
    }

    private var eqChart: some View {
        let points = state.eqPreset.previewCurve
        return Chart {
            RuleMark(y: .value("Ноль", 0.0))
                .lineStyle(StrokeStyle(lineWidth: 0.75))
                .foregroundStyle(Color.secondary.opacity(0.28))

            ForEach(Array(points.enumerated()), id: \.offset) { _, item in
                let band = cleanBandLabel(item.label)
                AreaMark(
                    x: .value("Частота", band),
                    yStart: .value("Ноль", -3.0),
                    yEnd: .value("дБ", item.gain)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.accentColor.opacity(0.30), Color.accentColor.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Частота", band),
                    y: .value("дБ", item.gain)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.6, lineCap: .round))
                .foregroundStyle(Color.accentColor)

                PointMark(
                    x: .value("Частота", band),
                    y: .value("дБ", item.gain)
                )
                .symbolSize(26)
                .foregroundStyle(Color.accentColor)
            }
        }
        .chartYScale(domain: -3.0...6.5)
        .chartYAxis {
            AxisMarks(values: [-2, 0, 3, 6]) { val in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                    .foregroundStyle(Color.primary.opacity(0.10))
                if let num = val.as(Int.self) {
                    AxisValueLabel {
                        Text(num > 0 ? "+\(num)" : "\(num)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks { val in
                if let label = val.as(String.self) {
                    AxisValueLabel {
                        Text(label)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .animation(.spring(response: 0.42, dampingFraction: 0.80), value: state.eqPreset)
    }

    private func shortEqTitle(_ preset: EqPreset) -> String {
        switch preset {
        case .original: return "Оригинал"
        case .deepBass: return "Глуб. бас"
        case .serenade: return "Серенада"
        case .pureBass: return "Чист. бас"
        }
    }
}
