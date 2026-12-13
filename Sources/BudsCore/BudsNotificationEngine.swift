import Foundation

public struct BudsNotificationPayload: Equatable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let body: String
    public let deepLink: String

    public init(id: String, title: String, body: String, deepLink: String = "air6pro://home") {
        self.id = id
        self.title = title
        self.body = body
        self.deepLink = deepLink
    }
}

public struct BudsBatteryAlertState: Codable, Equatable, Sendable {
    public var lowLeftSent: Bool
    public var lowRightSent: Bool
    public var lowCaseSent: Bool
    public var fullCaseSent: Bool

    public init(
        lowLeftSent: Bool = false,
        lowRightSent: Bool = false,
        lowCaseSent: Bool = false,
        fullCaseSent: Bool = false
    ) {
        self.lowLeftSent = lowLeftSent
        self.lowRightSent = lowRightSent
        self.lowCaseSent = lowCaseSent
        self.fullCaseSent = fullCaseSent
    }
}

/// Pure, deterministic battery notification evaluator (low earbud/case alerts + 100% charged).
public enum BudsNotificationEngine {
    public static func evaluateBatteryTransition(
        previous: BatteryState,
        current: BatteryState,
        alertState: BudsBatteryAlertState
    ) -> (state: BudsBatteryAlertState, notifications: [BudsNotificationPayload]) {
        var next = alertState
        var alerts: [BudsNotificationPayload] = []

        // Left bud low battery (<= 20%, resets above 25% or while charging)
        if let left = current.left {
            if current.leftCharging || left >= 26 {
                next.lowLeftSent = false
            } else if left <= 20 && !next.lowLeftSent {
                next.lowLeftSent = true
                let caseHint = current.caseLevel.map { " Заряд кейса: \($0)%." } ?? ""
                alerts.append(BudsNotificationPayload(
                    id: "air6pro.low.left",
                    title: "Левый наушник · \(left)%",
                    body: "Скоро разрядится — уберите в кейс.\(caseHint)"
                ))
            }
        }

        // Right bud low battery (<= 20%, resets above 25% or while charging)
        if let right = current.right {
            if current.rightCharging || right >= 26 {
                next.lowRightSent = false
            } else if right <= 20 && !next.lowRightSent {
                next.lowRightSent = true
                let caseHint = current.caseLevel.map { " Заряд кейса: \($0)%." } ?? ""
                alerts.append(BudsNotificationPayload(
                    id: "air6pro.low.right",
                    title: "Правый наушник · \(right)%",
                    body: "Скоро разрядится — уберите в кейс.\(caseHint)"
                ))
            }
        }

        // Case low battery (<= 15%, resets above 21% or while charging)
        if let caseLevel = current.caseLevel {
            if current.caseCharging || caseLevel >= 22 {
                next.lowCaseSent = false
            } else if caseLevel <= 15 && !next.lowCaseSent {
                next.lowCaseSent = true
                alerts.append(BudsNotificationPayload(
                    id: "air6pro.low.case",
                    title: "Кейс Air 6 Pro · \(caseLevel)%",
                    body: "Поставьте зарядный кейс на зарядку."
                ))
            }

            // Full charge alert when case transitions from charging <100% -> 100%
            if caseLevel < 98 {
                next.fullCaseSent = false
            } else if caseLevel == 100,
                      (previous.caseCharging || current.caseCharging),
                      let prevLevel = previous.caseLevel, prevLevel < 100,
                      !next.fullCaseSent {
                next.fullCaseSent = true
                alerts.append(BudsNotificationPayload(
                    id: "air6pro.full.case",
                    title: "Кейс заряжен · 100%",
                    body: "Realme Buds Air 6 Pro готовы к работе."
                ))
            }
        }

        return (next, alerts)
    }
}
