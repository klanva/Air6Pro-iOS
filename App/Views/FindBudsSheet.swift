import SwiftUI
import UIKit
import BudsCore

struct FindBudsSheet: View {
    @Bindable var viewModel: Air6ProViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var pulse = false

    private var isRinging: Bool { viewModel.state.isFindingBuds }
    private var controlsEnabled: Bool { viewModel.state.connectionStatus.isInteractive }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // Apple Find My-style concentric radar pulse (centered strictly on the earbuds)
                    ZStack(alignment: .center) {
                        ForEach(0..<3, id: \.self) { ring in
                            let diameter = 118 + CGFloat(ring) * 48
                            Circle()
                                .stroke(
                                    (isRinging ? Color.orange : Color.blue).opacity(isRinging ? 0.36 - Double(ring) * 0.09 : 0.14),
                                    lineWidth: 2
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
                            Text("Наушники издадут громкий звуковой сигнал, чтобы их было легко найти в комнате.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 24)
                        }
                    }

                    // Safety callout
                    HStack(spacing: 10) {
                        Image(systemName: "ear.trianglebadge.exclamationmark")
                            .foregroundStyle(.orange)
                        Text("Снимите наушники перед включением поиска — сигнал очень громкий.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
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
}
