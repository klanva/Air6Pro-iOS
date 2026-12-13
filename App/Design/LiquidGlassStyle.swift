import SwiftUI
import BudsCore

// MARK: - Centralized iOS 26/27 Liquid Glass Layer (Apple HIG 2026 Compliant)
// - Glass strictly on floating controls, chrome, navigation, and modal bars — NEVER on content rows/cards.
// - 100% synced with system Liquid Glass (Clear/Tinted), Reduce Transparency, Increase Contrast & Reduce Motion.
// - Zero duplicate in-app glass transparency settings.

private struct SheetMorphNamespaceKey: EnvironmentKey {
    static let defaultValue: Namespace.ID? = nil
}

public extension EnvironmentValues {
    var sheetMorphNamespace: Namespace.ID? {
        get { self[SheetMorphNamespaceKey.self] }
        set { self[SheetMorphNamespaceKey.self] = newValue }
    }
}

public struct GlassControlGroup<Content: View>: View {
    private let spacing: CGFloat
    private let content: () -> Content
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    public init(spacing: CGFloat = 10, @ViewBuilder content: @escaping () -> Content) {
        self.spacing = spacing
        self.content = content
    }

    public var body: some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *), !reduceTransparency {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
#else
        content()
#endif
    }
}

private struct FloatingGlassCapsuleModifier: ViewModifier {
    let tint: Color?
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *), !reduceTransparency {
            let tinted = tint.map { Glass.regular.tint($0) } ?? Glass.regular
            let finalGlass = interactive ? tinted.interactive() : tinted
            content
                .glassEffect(finalGlass, in: .capsule)
                .overlay {
                    if contrast == .increased {
                        Capsule().strokeBorder(Color.primary.opacity(0.35), lineWidth: 1)
                    }
                }
        } else {
            fallback(content)
        }
#else
        fallback(content)
#endif
    }

    @ViewBuilder
    private func fallback(_ content: Content) -> some View {
        if let tint {
            content.background(tint.gradient, in: Capsule())
        } else {
            content.background(.ultraThinMaterial, in: Capsule())
        }
    }
}

private struct FloatingGlassRoundedModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?
    let interactive: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *), !reduceTransparency {
            let tinted = tint.map { Glass.regular.tint($0) } ?? Glass.regular
            let finalGlass = interactive ? tinted.interactive() : tinted
            content
                .glassEffect(finalGlass, in: .rect(cornerRadius: cornerRadius))
                .overlay {
                    if contrast == .increased {
                        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.35), lineWidth: 1)
                    }
                }
        } else {
            fallback(content)
        }
#else
        fallback(content)
#endif
    }

    @ViewBuilder
    private func fallback(_ content: Content) -> some View {
        if let tint {
            content.background(tint, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            content.background(
                Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
    }
}

private struct AdaptiveGlassButtonModifier: ViewModifier {
    let prominent: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *), !reduceTransparency {
            if prominent {
                content.buttonStyle(.glassProminent)
            } else {
                content.buttonStyle(.glass)
            }
        } else {
            if prominent {
                content.buttonStyle(.borderedProminent)
            } else {
                content.buttonStyle(.bordered)
            }
        }
#else
        if prominent {
            content.buttonStyle(.borderedProminent)
        } else {
            content.buttonStyle(.bordered)
        }
#endif
    }
}

private struct AdaptiveSoftScrollEdgeModifier: ViewModifier {
    let edges: Edge.Set

    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: edges)
        } else {
            content
        }
#else
        content
#endif
    }
}

private struct AdaptiveTabBarMinimizeModifier: ViewModifier {
    func body(content: Content) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
#else
        content
#endif
    }
}

private struct ZoomSheetModifier<ID: Hashable>: ViewModifier {
    let sourceID: ID
    let namespace: Namespace.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if let namespace, !reduceMotion {
            content.navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        } else {
            content
        }
    }
}

public extension View {
    func floatingGlassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        modifier(FloatingGlassCapsuleModifier(tint: tint, interactive: interactive))
    }

    func floatingGlassRounded(cornerRadius: CGFloat = 14, tint: Color? = nil, interactive: Bool = true) -> some View {
        modifier(FloatingGlassRoundedModifier(cornerRadius: cornerRadius, tint: tint, interactive: interactive))
    }

    func adaptiveGlassButton(prominent: Bool = false) -> some View {
        modifier(AdaptiveGlassButtonModifier(prominent: prominent))
    }

    func adaptiveSoftScrollEdge(_ edges: Edge.Set = .vertical) -> some View {
        modifier(AdaptiveSoftScrollEdgeModifier(edges: edges))
    }

    func adaptiveTabBarMinimize() -> some View {
        modifier(AdaptiveTabBarMinimizeModifier())
    }

    @ViewBuilder
    func adaptiveBudsBottomAccessory<Accessory: View>(
        isEnabled: Bool,
        @ViewBuilder accessory: @escaping () -> Accessory
    ) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.1, *) {
            self.tabViewBottomAccessory(isEnabled: isEnabled, content: accessory)
        } else if #available(iOS 26.0, *) {
            if isEnabled {
                self.tabViewBottomAccessory(content: accessory)
            } else {
                self
            }
        } else {
            self
        }
#else
        self
#endif
    }

    @ViewBuilder
    func adaptiveSheetChrome(detents: Set<PresentationDetent> = [.large]) -> some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            // Native iOS 26/27 floating concentric Liquid Glass sheet
            self
                .presentationDetents(detents)
                .presentationDragIndicator(.visible)
        } else {
            self
                .presentationDetents(detents)
                .presentationDragIndicator(.visible)
                .presentationCornerRadius(28)
        }
#else
        self
            .presentationDetents(detents)
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(28)
#endif
    }

    @ViewBuilder
    func adaptiveZoomTransitionSource<ID: Hashable>(_ id: ID, in namespace: Namespace.ID?) -> some View {
        if let namespace {
            self.matchedTransitionSource(id: id, in: namespace)
        } else {
            self
        }
    }

    @ViewBuilder
    func adaptiveZoomSheetTransition<ID: Hashable>(sourceID: ID, in namespace: Namespace.ID?) -> some View {
        modifier(ZoomSheetModifier(sourceID: sourceID, namespace: namespace))
    }
}

/// Native iOS 26 Liquid Glass slider with magnetic tick marks and magnifying lens thumb.
public struct AdaptiveTickSlider: View {
    public let title: String
    @Binding public var value: Double
    public let range: ClosedRange<Double>
    public let step: Double
    public let ticks: [Double]
    public let minIcon: String?
    public let maxIcon: String?
    public let onTickChange: (() -> Void)?

    public init(
        title: String,
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double,
        ticks: [Double],
        minIcon: String? = nil,
        maxIcon: String? = nil,
        onTickChange: (() -> Void)? = nil
    ) {
        self.title = title
        self._value = value
        self.range = range
        self.step = step
        self.ticks = ticks
        self.minIcon = minIcon
        self.maxIcon = maxIcon
        self.onTickChange = onTickChange
    }

    private var steppedBinding: Binding<Double> {
        Binding(
            get: { min(range.upperBound, max(range.lowerBound, value)) },
            set: { raw in
                let clamped = min(range.upperBound, max(range.lowerBound, raw))
                if step > 0 {
                    let rawSnapped = clamped == range.upperBound ? clamped : range.lowerBound + ((clamped - range.lowerBound) / step).rounded() * step
                    let precision = step < 1.0 ? 100.0 : 1.0
                    let clean = (rawSnapped * precision).rounded() / precision
                    let tick = min(range.upperBound, max(range.lowerBound, clean))
                    if abs(value - tick) > step * 1e-6 { value = tick }
                } else {
                    value = clamped
                }
            }
        )
    }

    public var body: some View {
        sliderControl
            .onChange(of: value) { _, _ in
                onTickChange?()
            }
    }

    @ViewBuilder
    private var sliderControl: some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let minIcon, let maxIcon {
                Slider(value: steppedBinding, in: range) {
                    Text(title)
                } minimumValueLabel: {
                    Image(systemName: minIcon).foregroundStyle(.secondary)
                } maximumValueLabel: {
                    Image(systemName: maxIcon).foregroundStyle(.secondary)
                } ticks: {
                    SliderTickContentForEach(ticks, id: \.self) { tick in
                        SliderTick(tick)
                    }
                }
            } else {
                Slider(value: steppedBinding, in: range) {
                    Text(title)
                } ticks: {
                    SliderTickContentForEach(ticks, id: \.self) { tick in
                        SliderTick(tick)
                    }
                }
            }
        } else {
            legacySlider
        }
#else
        legacySlider
#endif
    }

    @ViewBuilder
    private var legacySlider: some View {
        if let minIcon, let maxIcon {
            Slider(value: $value, in: range, step: step) {
                Text(title)
            } minimumValueLabel: {
                Image(systemName: minIcon).foregroundStyle(.secondary)
            } maximumValueLabel: {
                Image(systemName: maxIcon).foregroundStyle(.secondary)
            }
        } else {
            Slider(value: $value, in: range, step: step) {
                Text(title)
            }
        }
    }
}

/// Floating bottom accessory seated natively above/inline with the iOS 26 Liquid Glass TabView
/// when Find My Earbuds is actively ringing or a Quick Status pill is active.
public struct BudsBottomAccessoryView: View {
    public let isFindingBuds: Bool
    public let remainingSeconds: Int
    public let noiseMode: NoiseMode
    public let ancLevel: AncLevel
    public let onTap: () -> Void
    public let onStopFind: () -> Void

    public var body: some View {
#if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            BudsBottomAccessoryPlacementBridge(
                isFindingBuds: isFindingBuds,
                remainingSeconds: remainingSeconds,
                noiseMode: noiseMode,
                ancLevel: ancLevel,
                onTap: onTap,
                onStopFind: onStopFind
            )
        } else {
            BudsBottomAccessoryContent(
                isFindingBuds: isFindingBuds,
                remainingSeconds: remainingSeconds,
                noiseMode: noiseMode,
                ancLevel: ancLevel,
                isInlinePlacement: false,
                onTap: onTap,
                onStopFind: onStopFind
            )
        }
#else
        BudsBottomAccessoryContent(
            isFindingBuds: isFindingBuds,
            remainingSeconds: remainingSeconds,
            noiseMode: noiseMode,
            ancLevel: ancLevel,
            isInlinePlacement: false,
            onTap: onTap,
            onStopFind: onStopFind
        )
#endif
    }
}

#if compiler(>=6.2)
@available(iOS 26.0, *)
private struct BudsBottomAccessoryPlacementBridge: View {
    let isFindingBuds: Bool
    let remainingSeconds: Int
    let noiseMode: NoiseMode
    let ancLevel: AncLevel
    let onTap: () -> Void
    let onStopFind: () -> Void
    @Environment(\.tabViewBottomAccessoryPlacement) private var placement

    var body: some View {
        BudsBottomAccessoryContent(
            isFindingBuds: isFindingBuds,
            remainingSeconds: remainingSeconds,
            noiseMode: noiseMode,
            ancLevel: ancLevel,
            isInlinePlacement: placement == .inline,
            onTap: onTap,
            onStopFind: onStopFind
        )
    }
}
#endif

private struct BudsBottomAccessoryContent: View {
    let isFindingBuds: Bool
    let remainingSeconds: Int
    let noiseMode: NoiseMode
    let ancLevel: AncLevel
    let isInlinePlacement: Bool
    let onTap: () -> Void
    let onStopFind: () -> Void

    var body: some View {
        if isFindingBuds {
            HStack(spacing: 10) {
                Image(systemName: "dot.radiowaves.left.and.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                    .symbolEffect(.variableColor.iterative)

                if isInlinePlacement {
                    Text("Сигнал · \(remainingSeconds) с")
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .lineLimit(1)
                } else {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Поиск Air 6 Pro")
                            .font(.caption.weight(.semibold))
                        Text("Звуковой сигнал · осталось \(remainingSeconds) с")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer(minLength: 6)

                Button("Стоп", action: onStopFind)
                    .font(.caption.weight(.semibold))
                    .tint(.orange)
                    .adaptiveGlassButton(prominent: true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
            .onTapGesture(perform: onTap)
        }
    }
}
