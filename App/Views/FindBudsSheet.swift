import SwiftUI
import UIKit
import BudsCore

struct FindBudsSheet: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var pulse = false

    private var state: Air6ProState { viewModel.state }
    private var isRinging: Bool { state.isFindingBuds }
    private var controlsEnabled: Bool { state.connectionStatus.isInteractive }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Apple Find My-style concentric radar pulse
                    ZStack(alignment: .center) {
                        ForEach(0..<3, id: \.self) { ring in
                            let diameter = 118 + CGFloat(ring) * 48
                            Circle()
                                .stroke(
                                    isRinging
                                        ? Color.orange.opacity(0.36 - Double(ring) * 0.09)
                                        : Color.primary.opacity(0.08),
                                    lineWidth: isRinging ? 2 : 1
                                )
                                .frame(width: diameter, height: diameter)
                                .scaleEffect(isRinging && pulse ? 1.10 : 0.94)
                                .opacity(isRinging && pulse ? 0.28 : 0.95)
                                .animation(
                                    isRinging
                                        ? .easeOut(duration: 1.4).repeatForever(autoreverses: false).delay(Double(ring) * 0.28)
                                        : .easeOut(duration: 0.25),
                                    value: pulse
                                )
                        }

                        Image("Air6ProHero")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 116)
                            .shadow(color: .black.opacity(0.18), radius: 14, y: 6)
                    }
                    .frame(width: 240, height: 240)
                    .padding(.top, 12)

                    VStack(spacing: 8) {
                        Text(isRinging ? "Воспроизводится сигнал" : "Найти Realme Buds Air 6 Pro")
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)

                        if isRinging {
                            Text("Автоматическое отключение через \(viewModel.findSecondsRemaining) с")
                                .font(.subheadline.monospacedDigit())
                                .foregroundStyle(.orange)
                                .contentTransition(.numericText())
                        } else {
                            Text("Наушники издадут громкий сигнал, чтобы их было легко найти в комнате.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                    }

                    // Live per-earbud status chips
                    if controlsEnabled {
                        HStack(spacing: 10) {
                            earbudStatusChip(side: "Левый", symbol: "earbud.left", level: state.battery.left, wear: state.wearLeft)
                            earbudStatusChip(side: "Правый", symbol: "earbud.right", level: state.battery.right, wear: state.wearRight)
                        }
                        .padding(.horizontal, 20)
                    }

                    // Context-aware safety callout
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.subheadline)
                            .foregroundStyle(.orange)
                        Text(
                            isRinging
                                ? "Остановите сигнал перед тем, как надеть наушники."
                                : "Снимите наушники перед запуском — сигнал очень громкий."
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .padding(.horizontal, 20)
                }
                .frame(maxWidth: .infinity)
                .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .safeAreaInset(edge: .bottom) {
                GlassControlGroup {
                    Button {
                        viewModel.toggleFindBuds()
                    } label: {
                        Label(
                            isRinging ? "Остановить сигнал" : "Включить звуковой сигнал",
                            systemImage: isRinging ? "stop.fill" : "speaker.wave.3.fill"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 34)
                    }
                    .controlSize(.large)
                    .tint(isRinging ? .orange : .blue)
                    .adaptiveGlassButton(prominent: true)
                    .disabled(!controlsEnabled)
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Поиск наушников")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Готово") {
                        dismiss()
                    }
                }
            }
            .task(id: isRinging) {
                pulse = false
                if isRinging {
                    try? await Task.sleep(for: .milliseconds(60))
                    pulse = true
                }
            }
        }
    }

    private func earbudStatusChip(side: String, symbol: String, level: Int?, wear: WearStatus?) -> some View {
        let statusText: String = {
            switch wear {
            case .inEar: return "В ухе"
            case .inCase: return "В кейсе"
            case .offEar: return "Вне кейса"
            default: return level.map { "\($0)%" } ?? "—"
            }
        }()
        return HStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.tint)
            VStack(alignment: .leading, spacing: 1) {
                Text(side)
                    .font(.caption.weight(.semibold))
                Text(level.map { "\(statusText) · \($0)%" } ?? statusText)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
