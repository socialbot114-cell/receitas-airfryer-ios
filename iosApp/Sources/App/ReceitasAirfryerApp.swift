import SwiftUI
import UserNotifications

@main
struct ReceitasAirfryerApp: App {
    @StateObject private var store: RecipeStore
    @StateObject private var notifications: CookingNotificationDelegate

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        // Lets UI tests start from a clean install.
        if arguments.contains("-ui-testing"), arguments.contains("-reset-data") {
            RecipeStore.eraseAll()
            UserDefaults.standard.removeObject(forKey: "hasCompletedOnboarding")
        }
        Self.useSerifLargeTitles()
        let delegate = CookingNotificationDelegate()
        UNUserNotificationCenter.current().delegate = delegate
        _notifications = StateObject(wrappedValue: delegate)
        _store = StateObject(wrappedValue: RecipeStore())
    }

    /// Navigation titles share the serif face used by the in-content headings.
    private static func useSerifLargeTitles() {
        let base = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
        guard let descriptor = base.withDesign(.serif)?.withSymbolicTraits(.traitBold) else { return }
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: UIFont(descriptor: descriptor, size: 0)]
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(notifications)
        }
    }
}
