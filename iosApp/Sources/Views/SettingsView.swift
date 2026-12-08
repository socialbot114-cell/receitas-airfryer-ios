import SwiftUI
import UIKit
import UserNotifications

struct SettingsView: View {
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = true
    @State private var notificationStatus: UNAuthorizationStatus?

    private var versionDescription: String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "—"
        let build = info["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Sua cozinha") {
                    LabeledContent("Receitas offline", value: "\(store.repository.payload.recipes.count)")
                    LabeledContent("Favoritas", value: "\(store.favorites.count)")
                    LabeledContent("Ingredientes na despensa", value: "\(store.pantry.count)")
                }

                Section {
                    switch notificationStatus {
                    case .authorized, .provisional, .ephemeral:
                        Label("Avisos ativados", systemImage: "bell.badge.fill")
                    case .denied:
                        Button("Ativar nos Ajustes do iPhone") {
                            if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                        }
                    default:
                        Button("Ativar avisos do timer") {
                            CookingTimerNotifier.requestAuthorization { _ in refreshStatus() }
                        }
                    }
                } header: {
                    Text("Timer")
                } footer: {
                    Text("As notificações são usadas somente para avisar o fim de um passo.")
                }

                Section("Apresentação") {
                    Button("Rever a introdução") {
                        dismiss()
                        hasCompletedOnboarding = false
                    }
                }

                Section {
                    if let url = URL(string: "https://apps.apple.com/app/id6813681707?action=write-review") {
                        Link(destination: url) {
                            Label("Avaliar na App Store", systemImage: "star")
                        }
                    }
                    LabeledContent("Versão", value: versionDescription)
                } header: {
                    Text("Sobre")
                } footer: {
                    Text("Sem conta, sem anúncios e sem coleta de dados. Favoritos e preferências ficam só neste aparelho. Tempos, temperaturas e calorias são estimativas.")
                }
            }
            .navigationTitle("Ajustes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("OK") { dismiss() }
                }
            }
        }
        .onAppear(perform: refreshStatus)
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshStatus() }
        }
    }

    private func refreshStatus() {
        CookingTimerNotifier.authorizationStatus { notificationStatus = $0 }
    }
}
