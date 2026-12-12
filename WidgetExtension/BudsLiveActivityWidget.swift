import ActivityKit
import WidgetKit
import SwiftUI
import AppIntents
import BudsCore

@available(iOS 16.2, *)
struct BudsLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: Air6ProActivityAttributes.self) { context in
            // Pure native iOS 26/27 Liquid Glass Lock Screen surface — NO opaque black tint!
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    Image(systemName: context.state.isFindingBuds ? "dot.radiowaves.left.and.right" : "earbuds")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(context.state.isFindingBuds ? .orange : .blue)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.deviceName)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        Text(statusSubtitle(context.state))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer()

                    Button(intent: CycleNoiseModeWidgetIntent()) {
                        Label(context.state.noiseMode.shortTitle, systemImage: context.state.noiseMode.compactSymbolName)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.accentColor.opacity(0.18), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 10) {
                    liveBatteryChip(title: "Левый", level: context.state.leftBattery, charging: context.state.leftCharging)
                    liveBatteryChip(title: "Правый", level: context.state.rightBattery, charging: context.state.rightCharging)
                    liveBatteryChip(title: "Кейс", level: context.state.caseBattery, charging: context.state.caseCharging)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .activitySystemActionForegroundColor(.primary)
            .widgetURL(URL(string: "air6pro://home"))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label("Air 6 Pro", systemImage: "earbuds")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.blue)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Label(context.state.noiseMode.shortTitle, systemImage: context.state.noiseMode.compactSymbolName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack(spacing: 12) {
                        liveBatteryChip(title: "L", level: context.state.leftBattery, charging: context.state.leftCharging)
                        liveBatteryChip(title: "R", level: context.state.rightBattery, charging: context.state.rightCharging)
                        liveBatteryChip(title: "Кейс", level: context.state.caseBattery, charging: context.state.caseCharging)
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.noiseMode.compactSymbolName)
                    .foregroundStyle(.blue)
            } compactTrailing: {
                Text(minBatteryText(context.state))
                    .font(.caption2.monospacedDigit().weight(.semibold))
            } minimal: {
                Image(systemName: "earbuds")
                    .foregroundStyle(.blue)
            }
            .widgetURL(URL(string: "air6pro://home"))
        }
    }

    private func statusSubtitle(_ s: Air6ProActivityAttributes.ContentState) -> String {
        if s.isFindingBuds {
            return "Воспроизводится звуковой сигнал поиска"
        }
        let ancText = s.noiseMode == .anc ? "Шумодав · \(s.ancLevel.title)" : s.noiseMode.title
        if s.connectedDeviceCount >= 2 {
            return "\(ancText) · 2 устройства"
        }
        return ancText
    }

    private func minBatteryText(_ s: Air6ProActivityAttributes.ContentState) -> String {
        let levels = [s.leftBattery, s.rightBattery].compactMap { $0 }
        guard let lowest = levels.min() else { return "—" }
        return "\(lowest)%"
    }

    private func liveBatteryChip(title: String, level: Int?, charging: Bool) -> some View {
        HStack(spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Spacer(minLength: 2)
            if charging {
                Image(systemName: "bolt.fill")
                    .font(.caption2)
                    .foregroundStyle(.green)
            }
            Text(level.map { "\($0)%" } ?? "—")
                .font(.caption.monospacedDigit().weight(.semibold))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}
