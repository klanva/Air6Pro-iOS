import Foundation
import Observation
import BudsCore
#if canImport(UserNotifications)
import UserNotifications
#endif

#if canImport(UserNotifications)
private final class BudsNotificationDelegateProxy: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }
}
#endif

@Observable
@MainActor
public final class BudsNotificationManager {
    public private(set) var isAuthorized = false
    public private(set) var isDenied = false

#if canImport(UserNotifications)
    @ObservationIgnored private let delegateProxy = BudsNotificationDelegateProxy()
#endif
    @ObservationIgnored private var configured = false

    public init() {}

    public func configure() {
        guard !configured else { return }
        configured = true
#if canImport(UserNotifications)
        UNUserNotificationCenter.current().delegate = delegateProxy
#endif
        Task { await refreshAuthorizationStatus() }
    }

    public func refreshAuthorizationStatus() async {
#if canImport(UserNotifications)
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            isAuthorized = true
            isDenied = false
        case .denied:
            isAuthorized = false
            isDenied = true
        default:
            isAuthorized = false
            isDenied = false
        }
#endif
    }

    @discardableResult
    public func requestAuthorizationIfNeeded() async -> Bool {
#if canImport(UserNotifications)
        configure()
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            isAuthorized = true
            isDenied = false
            return true
        case .denied:
            isAuthorized = false
            isDenied = true
            return false
        default:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
            await refreshAuthorizationStatus()
            return granted
        }
#else
        return false
#endif
    }

    public func deliver(_ payloads: [BudsNotificationPayload]) async {
#if targetEnvironment(simulator)
        if ProcessInfo.processInfo.environment["AIR6PRO_PREVIEW"] != nil { return }
#endif
        guard !payloads.isEmpty else { return }
        await refreshAuthorizationStatus()
        guard isAuthorized else { return }
#if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        for payload in payloads {
            let content = UNMutableNotificationContent()
            content.title = payload.title
            content.body = payload.body
            content.sound = .default
            content.userInfo = ["deepLink": payload.deepLink]
            let request = UNNotificationRequest(identifier: payload.id, content: content, trigger: nil)
            try? await center.add(request)
        }
#endif
    }
}
