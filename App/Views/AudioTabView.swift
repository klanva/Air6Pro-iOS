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
                // 1. Clean Apple Music-Style EQ Curve + Preset Switcher
                Section("Эквалайзер") {
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(presetDisplayTitle(state.eqPreset))
                                .font(.headline)
                            Text(state.eqPreset.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        eqChart
                            .frame(height: 122)

                        Picker("Пресет эквалайзера", selection: eqPresetBinding) {
                            ForEach(EqPreset.allCases) { preset in
                                Text(shortEqTitle(preset)).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(!controlsEnabled)
                    }
                    .padding(.vertical, 6)
                }

                // 2. Audio Features (Consistent System Iconography)
                Section("Звук") {
                    Toggle(isOn: spatialBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Пространственное аудио")
                                Text("Объёмное звучание в фильмах и музыке")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "person.spatialaudio.fill")
                                .foregroundStyle(.tint)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: gameModeBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Игровой режим")
                                Text("Минимальная задержка звука в играх и видео")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "gamecontroller.fill")
                                .foregroundStyle(.tint)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: autoVolumeBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Выравнивание громкости")
                                Text("Автоматически сглаживает резкие перепады")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "speaker.wave.2.fill")
                                .foregroundStyle(.tint)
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
                                .foregroundStyle(.tint)
                        }
                    }
                    .disabled(!controlsEnabled)
                }

                // 3. Smart Sensors & Codec Flag
                Section {
                    Toggle(isOn: wearDetectBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Датчик уха")
                                Text("Автопауза при снятии наушника")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "ear.badge.checkmark")
                                .foregroundStyle(.tint)
                        }
                    }
                    .disabled(!controlsEnabled)

                    Toggle(isOn: ldacBinding) {
                        Label {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("LDAC для второго устройства")
                                Text("Высокий битрейт на Android и ПК")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        } icon: {
                            Image(systemName: "hifispeaker.2.fill")
                                .foregroundStyle(.tint)
                        }
                    }
                    .disabled(!controlsEnabled)
                } header: {
                    Text("Датчики и кодек")
                } footer: {
                    Text("iPhone использует AAC. Флаг LDAC сохраняется в наушниках для второго устройства по Multipoint.")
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
                    yStart: .value("База", -3.0),
                    yEnd: .value("дБ", item.gain)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color.accentColor.opacity(0.26), Color.accentColor.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("Частота", band),
                    y: .value("дБ", item.gain)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                .foregroundStyle(Color.accentColor)
            }
        }
        .chartYScale(domain: -3.0...6.2)
        .chartYAxis {
            AxisMarks(values: [-3, 0, 3, 6]) { val in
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
        case .deepBass: return "Бас+"
        case .serenade: return "Вокал"
        case .pureBass: return "Чистый"
        }
    }

    private func presetDisplayTitle(_ preset: EqPreset) -> String {
        switch preset {
        case .original: return "Оригинальный звук"
        case .deepBass: return "Глубокий бас"
        case .serenade: return "Акцент на вокал"
        case .pureBass: return "Чистый бас"
        }
    }
}
