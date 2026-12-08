import Foundation
import UserNotifications

/// Schedules a local notification for the running step timer so the cook is
/// alerted even when the app is in the background or the screen is locked.
enum CookingTimerNotifier {
    private static let identifierPrefix = "cooking-step-timer."

    static func identifier(for recipeID: String) -> String {
        identifierPrefix + recipeID
    }

    static func recipeID(from identifier: String) -> String? {
        guard identifier.hasPrefix(identifierPrefix) else { return nil }
        return String(identifier.dropFirst(identifierPrefix.count))
    }

    /// UI tests skip the system dialog, except the one that checks the alert itself.
    private static var isUITesting: Bool {
        let arguments = ProcessInfo.processInfo.arguments
        return arguments.contains("-ui-testing") && !arguments.contains("-allow-notifications")
    }

    /// Asks for permission (iOS only shows the dialog the first time) and reports
    /// on the main queue whether alerts are allowed.
    static func requestAuthorization(completion: @escaping (Bool) -> Void = { _ in }) {
        guard !isUITesting else { completion(false); return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { granted, _ in
            DispatchQueue.main.async { completion(granted) }
        }
    }

    static func authorizationStatus(completion: @escaping (UNAuthorizationStatus) -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            let status = settings.authorizationStatus
            DispatchQueue.main.async { completion(status) }
        }
    }

    static func content(recipeName: String, stepNumber: Int) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Tempo concluído"
        content.body = "\(recipeName): passo \(stepNumber) pronto. Confira o alimento antes de continuar."
        content.sound = .default
        return content
    }

    static func schedule(recipeID: String, recipeName: String, stepNumber: Int, after seconds: Int) {
        cancel(recipeID: recipeID)
        guard seconds > 0, !isUITesting else { return }
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request = UNNotificationRequest(identifier: identifier(for: recipeID), content: content(recipeName: recipeName, stepNumber: stepNumber), trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    static func cancel(recipeID: String) {
        let center = UNUserNotificationCenter.current()
        let requestID = identifier(for: recipeID)
        center.removePendingNotificationRequests(withIdentifiers: [requestID])
        center.removeDeliveredNotifications(withIdentifiers: [requestID])
    }
}

/// Shows timer alerts while the app is open and reports which recipe the user
/// tapped, so the app can return straight to cooking mode.
final class CookingNotificationDelegate: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published var openedRecipeID: String?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let recipeID = CookingTimerNotifier.recipeID(from: response.notification.request.identifier)
        DispatchQueue.main.async { [weak self] in
            self?.openedRecipeID = recipeID
            completionHandler()
        }
    }
}
