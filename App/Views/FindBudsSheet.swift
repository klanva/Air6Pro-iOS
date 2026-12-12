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
            VStack(spacing: 24) {
                Spacer(minLength: 8)

                // Apple Find My-style concentric radar pulse
                ZStack {
                    ForEach(0..<3, id: \.self) { ring in
                        Circle()
                            .stroke(
                                (isRinging ? Color.orange : Color.blue).opacity(isRinging ? 0.34 - Double(ring) * 0.09 : 0.14),
                                lineWidth: 2
                            )
                            .frame(width: 110 + CGFloat(ring) * 52, height: 110 + CGFloat(ring) * 52)
                            .scaleEffect(isRinging && pulse ? 1.12 : 0.94)
                            .opacity(isRinging && pulse ? 0.25 : 0.95)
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
                .frame(height: 230)

                VStack(spacing: 8) {
                    Text(isRinging ? "Воспроизводится сигнал" : "Найти Realme Buds Air 6 Pro")
                        .font(.title3.weight(.semibold))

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
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 20)

                Spacer(minLength: 8)

                GlassControlGroup {
                    Button {
                        viewModel.toggleFindBuds()
                    } label: {
                        Label(
                            isRinging ? "Остановить сигнал" : "Включить звуковой сигнал",
                            systemImage: isRinging ? "stop.fill" : "speaker.wave.3.fill"
                        )
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .tint(isRinging ? .orange : .blue)
                    .adaptiveGlassButton(prominent: true)
                    .disabled(!controlsEnabled)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 16)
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
            .onAppear {
                pulse = isRinging
            }
            .onChange(of: isRinging) { _, active in
                pulse = active
            }
        }
    }
}
