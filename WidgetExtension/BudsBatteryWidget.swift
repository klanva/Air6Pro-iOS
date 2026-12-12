import WidgetKit
import SwiftUI
import UIKit
import AppIntents
import BudsCore

struct BudsWidgetEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedBudsSnapshot
}

struct BudsBatteryTimelineProvider: TimelineProvider {
    private let store = Air6ProSharedStore()

    func placeholder(in context: Context) -> BudsWidgetEntry {
        BudsWidgetEntry(date: Date(), snapshot: .placeholder)
    }

    func getSnapshot(in context: Context, completion: @escaping (BudsWidgetEntry) -> Void) {
        let snap = store.loadSnapshot() ?? .placeholder
        completion(BudsWidgetEntry(date: Date(), snapshot: snap))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BudsWidgetEntry>) -> Void) {
        let snap = store.loadSnapshot() ?? SharedBudsSnapshot()
        let entry = BudsWidgetEntry(date: Date(), snapshot: snap)
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date().addingTimeInterval(900)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct BudsBatteryWidget: Widget {
    static let kind = "Air6ProBatteryWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: Self.kind, provider: BudsBatteryTimelineProvider()) { entry in
            BudsWidgetEntryView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("Air 6 Pro")
        .description("Заряд левого, правого наушника, кейса и быстрое переключение шумоподавления.")
        .supportedFamilies([
            .systemSmall,
            .systemMedium,
            .accessoryCircular,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}

private struct BudsWidgetEntryView: View {
    let entry: BudsWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall:
            smallView
        case .systemMedium:
            mediumView
        case .accessoryCircular:
            accessoryCircularView
        case .accessoryRectangular:
            accessoryRectangularView
        case .accessoryInline:
            accessoryInlineView
        default:
            smallView
        }
    }

    // MARK: - Home Screen Small (Apple Batteries 3-Ring Layout)

    private var smallView: some View {
        let s = entry.snapshot
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "earbuds")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.blue)
                Text("Air 6 Pro")
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer()
                Circle()
                    .fill(s.isConnected || s.isPreview ? Color.green : Color(.tertiaryLabel))
                    .frame(width: 7, height: 7)
            }

            HStack(spacing: 8) {
                WidgetBatteryRing(label: "L", level: s.leftBattery, charging: s.leftCharging, size: 38)
                WidgetBatteryRing(label: "R", level: s.rightBattery, charging: s.rightCharging, size: 38)
                WidgetBatteryRing(label: "К", level: s.caseBattery, charging: s.caseCharging, size: 38)
            }
            .frame(maxWidth: .infinity)

            Button(intent: CycleNoiseModeWidgetIntent()) {
                HStack(spacing: 5) {
                    Image(systemName: s.noiseMode.compactSymbolName)
                        .font(.caption2.weight(.semibold))
                    Text(s.noiseMode.shortTitle)
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(modeTint(s.noiseMode).opacity(0.16), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .widgetURL(URL(string: "air6pro://home"))
    }

    // MARK: - Home Screen Medium (Rings + Interactive 3-Mode ANC Switcher)

    private var mediumView: some View {
        let s = entry.snapshot
        return VStack(spacing: 12) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Image(systemName: "earbuds")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.blue)
                        Text("Air 6 Pro")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text(s.noiseMode == .anc ? "Шумодав · \(s.ancLevel.title)" : s.noiseMode.title)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    let activeCount = s.connectedDevices.filter(\.isConnected).count
                    if activeCount > 0 {
                        Label("\(activeCount) устр.", systemImage: "laptopcomputer.and.iphone")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 10) {
                    WidgetBatteryRing(label: "L", level: s.leftBattery, charging: s.leftCharging, size: 44)
                    WidgetBatteryRing(label: "R", level: s.rightBattery, charging: s.rightCharging, size: 44)
                    WidgetBatteryRing(label: "Кейс", level: s.caseBattery, charging: s.caseCharging, size: 44)
                }
            }

            // Interactive 1-tap ANC Switcher directly on the Home Screen
            HStack(spacing: 8) {
                noiseModeButton(.anc, active: s.noiseMode == .anc)
                noiseModeButton(.off, active: s.noiseMode == .off)
                noiseModeButton(.transparency, active: s.noiseMode == .transparency)
            }
        }
        .widgetURL(URL(string: "air6pro://home"))
    }

    private func noiseModeButton(_ mode: NoiseMode, active: Bool) -> some View {
        Button(intent: SetNoiseModeWidgetIntent(mode: mode)) {
            HStack(spacing: 5) {
                Image(systemName: mode.compactSymbolName)
                    .font(.caption2.weight(.semibold))
                Text(mode.shortTitle)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .foregroundStyle(active ? Color.white : Color.primary)
            .background(
                active ? modeTint(mode) : Color.primary.opacity(0.08),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Lock Screen Accessories

    private var accessoryCircularView: some View {
        let s = entry.snapshot
        let minLevel = minEarbud(s) ?? s.caseBattery ?? 0
        return Gauge(value: Double(minLevel), in: 0...100) {
            Image(systemName: "earbuds")
        } currentValueLabel: {
            Text(minEarbud(s).map { "\($0)" } ?? "—")
                .font(.system(.body, design: .rounded).monospacedDigit().weight(.semibold))
        }
        .gaugeStyle(.accessoryCircular)
        .widgetURL(URL(string: "air6pro://home"))
    }

    private var accessoryRectangularView: some View {
        let s = entry.snapshot
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: s.noiseMode.compactSymbolName)
                    .font(.caption.weight(.semibold))
                Text("Air 6 Pro · \(s.noiseMode.shortTitle)")
                    .font(.headline)
                    .lineLimit(1)
            }
            Text("L \(pct(s.leftBattery)) · R \(pct(s.rightBattery)) · К \(pct(s.caseBattery))")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "air6pro://home"))
    }

    private var accessoryInlineView: some View {
        let s = entry.snapshot
        return Label {
            Text("Air 6 Pro \(pct(minEarbud(s))) · \(s.noiseMode.shortTitle)")
        } icon: {
            Image(systemName: s.noiseMode.compactSymbolName)
        }
        .widgetURL(URL(string: "air6pro://home"))
    }

    // MARK: - Helpers

    private func minEarbud(_ s: SharedBudsSnapshot) -> Int? {
        switch (s.leftBattery, s.rightBattery) {
        case let (l?, r?): return min(l, r)
        case let (l?, nil): return l
        case let (nil, r?): return r
        case (nil, nil): return nil
        }
    }

    private func pct(_ value: Int?) -> String {
        value.map { "\($0)%" } ?? "—"
    }

    private func modeTint(_ mode: NoiseMode) -> Color {
        switch mode {
        case .anc: return .blue
        case .transparency: return .teal
        case .off: return .gray
        }
    }
}

private struct WidgetBatteryRing: View {
    let label: String
    let level: Int?
    let charging: Bool
    let size: CGFloat

    private var fraction: Double {
        guard let level else { return 0 }
        return min(1.0, max(0.0, Double(level) / 100.0))
    }

    private var ringColor: Color {
        guard let level else { return Color(.tertiaryLabel) }
        if charging { return .green }
        if level <= 20 { return .red }
        if level <= 35 { return .orange }
        return .green
    }

    var body: some View {
        VStack(spacing: 3) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: 4.5)
                Circle()
                    .trim(from: 0, to: fraction)
                    .stroke(ringColor, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
                    .rotationEffect(.degrees(-90))

                VStack(spacing: 0) {
                    Text(level.map { "\($0)" } ?? "—")
                        .font(.system(size: size * 0.28, weight: .bold, design: .rounded).monospacedDigit())
                    if charging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 7, weight: .bold))
                            .foregroundStyle(.green)
                    }
                }
            }
            .frame(width: size, height: size)

            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}
