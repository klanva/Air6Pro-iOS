import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif
import BudsCore

@MainActor
public final class BudsLiveActivityController {
    private var lastPushedState: Air6ProActivityAttributes.ContentState?

    public var isSupported: Bool {
#if canImport(ActivityKit)
        if #available(iOS 16.2, *) {
            return ActivityAuthorizationInfo().areActivitiesEnabled
        }
#endif
        return false
    }

    public var isActive: Bool {
#if canImport(ActivityKit)
        if #available(iOS 16.2, *) {
            return !Activity<Air6ProActivityAttributes>.activities.isEmpty
        }
#endif
        return false
    }

    public func startOrUpdate(with state: Air6ProState) {
#if canImport(ActivityKit)
        guard #available(iOS 16.2, *), ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let contentState = Air6ProActivityAttributes.ContentState(from: state)
        let content = ActivityContent(state: contentState, staleDate: Date().addingTimeInterval(600))

        if let existing = Activity<Air6ProActivityAttributes>.activities.first {
            guard lastPushedState != contentState else { return }
            lastPushedState = contentState
            Task {
                await existing.update(content)
            }
        } else {
            let attributes = Air6ProActivityAttributes(deviceName: state.deviceName)
            do {
                _ = try Activity.request(attributes: attributes, content: content, pushType: nil)
                lastPushedState = contentState
            } catch {
                // Live Activity denied or limit reached
            }
        }
#endif
    }

    public func updateIfActive(with state: Air6ProState) {
        guard isActive else { return }
        startOrUpdate(with: state)
    }

    public func endAll() {
#if canImport(ActivityKit)
        guard #available(iOS 16.2, *) else { return }
        lastPushedState = nil
        for activity in Activity<Air6ProActivityAttributes>.activities {
            Task {
                await activity.end(nil, dismissalPolicy: .immediate)
            }
        }
#endif
    }
}
