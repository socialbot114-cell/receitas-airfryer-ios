import StoreKit
import SwiftUI
import UIKit
import UserNotifications

/// Full-screen step by step companion. Closing it keeps the step and any running
/// timer, so the cook can browse and come back.
struct CookingModeView: View {
    let recipe: Recipe
    @EnvironmentObject private var store: RecipeStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.requestReview) private var requestReview
    @State private var askForReview = false
    @State private var step = 0
    @State private var timer: CookingTimer
    @State private var restoredSession = false
    @State private var isFinished = false
    @State private var showTimerCompletion = false
    @State private var confirmEnd = false
    @State private var alertsDenied = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init(recipe: Recipe) {
        self.recipe = recipe
        _timer = State(initialValue: CookingTimer(duration: (recipe.steps.first?.minutes ?? 0) * 60))
    }

    private var isRegular: Bool { horizontalSizeClass == .regular }
    private var isLastStep: Bool { step + 1 >= recipe.steps.count }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            ScrollView {
                Group {
                    if isFinished { completionView }
                    else if recipe.steps.indices.contains(step) { cookingView }
                }
                .readableWidth(980)
                .padding(.horizontal, isRegular ? 32 : 20)
                .padding(.vertical, 16)
            }
            if !isFinished { stepNavigation }
        }
        .background(ReceitasTheme.background.ignoresSafeArea())
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            restoreSessionIfNeeded()
            refreshAlertStatus()
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(tick) { date in refreshTimer(at: date) }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && !isFinished {
                refreshTimer(at: Date())
                saveSession()
                syncNotification()
                refreshAlertStatus()
            }
        }
        .alert("Tempo concluído", isPresented: $showTimerCompletion) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Este passo está pronto. Confira o alimento antes de continuar.")
        }
        .confirmationDialog("Encerrar este preparo?", isPresented: $confirmEnd, titleVisibility: .visible) {
            Button("Encerrar preparo", role: .destructive) { endSession() }
            Button("Continuar cozinhando", role: .cancel) {}
        } message: {
            Text("O passo atual e o timer serão descartados.")
        }
    }

    // MARK: Chrome

    private var topBar: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down")
                        .font(.headline)
                        .foregroundStyle(ReceitasTheme.ink)
                        .frame(width: 44, height: 44)
                        .background(ReceitasTheme.tint, in: Circle())
                }
                .accessibilityLabel("Fechar modo cozinhar")
                Text(recipe.name)
                    .font(.headline)
                    .foregroundStyle(ReceitasTheme.ink)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(maxWidth: .infinity)
                Button { confirmEnd = true } label: {
                    Image(systemName: "stop.fill")
                        .font(.footnote)
                        .foregroundStyle(ReceitasTheme.inkSecondary)
                        .frame(width: 44, height: 44)
                        .background(ReceitasTheme.tint, in: Circle())
                }
                .opacity(isFinished ? 0 : 1)
                .disabled(isFinished)
                .accessibilityLabel("Encerrar preparo")
                .accessibilityHidden(isFinished)
            }
            if !isFinished {
                HStack(spacing: 5) {
                    ForEach(recipe.steps.indices, id: \.self) { index in
                        Capsule()
                            .fill(index <= step ? ReceitasTheme.ember : ReceitasTheme.hairline)
                            .frame(height: 5)
                    }
                }
                // A 5pt bar is too small to tap or hit-test; the frame gives it a 44pt target.
                .frame(height: 44)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Progresso da receita")
                .accessibilityValue("Passo \(step + 1) de \(recipe.steps.count)")
            }
        }
        .readableWidth(980)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 4)
    }

    private var stepNavigation: some View {
        HStack(spacing: 12) {
            if step > 0 {
                Button("Anterior") { move(to: step - 1) }
                    .buttonStyle(SecondaryButtonStyle())
            }
            Button(isLastStep ? "Concluir" : "Próximo") { advance() }
                .buttonStyle(PrimaryButtonStyle())
        }
        .readableWidth(560)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .background(.bar)
    }

    // MARK: Step

    @ViewBuilder
    private var cookingView: some View {
        if isRegular && timer.duration > 0 {
            HStack(alignment: .center, spacing: 40) {
                stepContent.frame(maxWidth: .infinity)
                timerPanel.frame(maxWidth: 400)
            }
            .frame(minHeight: 520)
        } else {
            VStack(spacing: 22) {
                stepContent
                if timer.duration > 0 { timerPanel }
            }
        }
    }

    private var stepContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Passo \(step + 1) de \(recipe.steps.count)")
                .font(.headline)
                .foregroundStyle(ReceitasTheme.ember)
            Text(recipe.steps[step].instruction)
                .font(ReceitasTheme.serif(isRegular ? .largeTitle : .title, weight: .semibold))
                .foregroundStyle(ReceitasTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
            toolHint
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var toolHint: some View {
        let tool = ComponentArtwork.tool(for: recipe.steps[step].instruction)
        return HStack(spacing: 12) {
            RecipeBundleImage(name: tool.assetName)
                .frame(width: 46, height: 46)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Dica da Vovó")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(ReceitasTheme.ink)
                Text(tool.tip)
                    .font(.footnote)
                    .foregroundStyle(ReceitasTheme.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(ReceitasTheme.tint, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    // MARK: Timer

    private var timerPanel: some View {
        VStack(spacing: 18) {
            ZStack {
                Circle().stroke(ReceitasTheme.tint, lineWidth: 14)
                Circle()
                    .trim(from: 0, to: timer.remainingFraction)
                    .stroke(
                        timer.remainingSeconds == 0 ? ReceitasTheme.herb : ReceitasTheme.ember,
                        style: StrokeStyle(lineWidth: 14, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.4), value: timer.remainingFraction)
                VStack(spacing: 4) {
                    Text(timer.remainingSeconds.clockText)
                        .font(.system(size: 62, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                        .foregroundStyle(ReceitasTheme.ink)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .accessibilityLabel("Tempo restante")
                        .accessibilityValue("\(timer.remainingSeconds / 60) minutos e \(timer.remainingSeconds % 60) segundos")
                    Text(timer.remainingSeconds == 0 ? "Pronto!" : "\(recipe.temperature)°C")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ReceitasTheme.inkSecondary)
                }
                .padding(26)
            }
            .frame(width: 244, height: 244)

            Button {
                toggleTimer()
            } label: {
                Label(timerActionTitle, systemImage: timer.isRunning ? "pause.fill" : "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(timer.remainingSeconds == 0)
            .opacity(timer.remainingSeconds == 0 ? 0.5 : 1)

            HStack(spacing: 12) {
                Button("+1 min") { addMinute() }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("Adicionar um minuto")
                Button("Reiniciar") { resetTimer() }
                    .buttonStyle(SecondaryButtonStyle())
            }

            if alertsDenied {
                Button {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
                } label: {
                    Label("Avisos desativados. Toque para ativar.", systemImage: "bell.slash")
                        .font(.footnote.weight(.semibold))
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .cardSurface(radius: 28)
    }

    private var timerActionTitle: String {
        if timer.isRunning { return "Pausar" }
        return timer.remainingSeconds < timer.duration ? "Continuar" : "Iniciar timer"
    }

    private var completionView: some View {
        VStack(spacing: 22) {
            RecipeImage(recipe: recipe, height: 220, radius: 28)
                .frame(maxWidth: 320)
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 44))
                .foregroundStyle(ReceitasTheme.herb)
                .accessibilityHidden(true)
            Text("Receita concluída")
                .font(ReceitasTheme.serif(.largeTitle))
                .foregroundStyle(ReceitasTheme.ink)
            Text("Bom apetite! Sirva com cuidado e confira a temperatura do alimento.")
                .multilineTextAlignment(.center)
                .foregroundStyle(ReceitasTheme.inkSecondary)
            VStack(spacing: 12) {
                Button {
                    store.toggleFavorite(recipe)
                } label: {
                    Label(
                        store.isFavorite(recipe) ? "Salva nos favoritos" : "Salvar nos favoritos",
                        systemImage: store.isFavorite(recipe) ? "heart.fill" : "heart"
                    )
                }
                .buttonStyle(SecondaryButtonStyle())
                Button("Fechar") { dismiss() }
                    .buttonStyle(PrimaryButtonStyle())
            }
            .frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 12)
        .task {
            guard askForReview else { return }
            // Let the celebration settle first; leaving the screen cancels this.
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled else { return }
            askForReview = false
            requestReview()
        }
    }

    // MARK: State

    private func restoreSessionIfNeeded() {
        guard !restoredSession else { return }
        restoredSession = true
        guard !recipe.steps.isEmpty else { return }

        if let session = store.cookingSession(for: recipe.id), recipe.steps.indices.contains(session.stepIndex) {
            step = session.stepIndex
            timer = session.timer
            if timer.refresh(at: Date()) { showTimerCompletion = true }
        } else {
            step = 0
            timer = CookingTimer(duration: recipe.steps[0].minutes * 60)
        }
        saveSession()
        syncNotification()
    }

    private func move(to newStep: Int) {
        step = newStep
        timer = CookingTimer(duration: recipe.steps[newStep].minutes * 60)
        saveSession()
        syncNotification()
        // The button keeps VoiceOver focus, so the new step must be spoken explicitly.
        UIAccessibility.post(
            notification: .announcement,
            argument: "Passo \(newStep + 1) de \(recipe.steps.count). \(recipe.steps[newStep].instruction)"
        )
    }

    private func advance() {
        guard !isLastStep else {
            timer.pause(at: Date())
            store.clearCookingSession(for: recipe.id)
            CookingTimerNotifier.cancel(recipeID: recipe.id)
            let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
            askForReview = store.registerCompletion(appVersion: version)
            isFinished = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
            UIAccessibility.post(notification: .announcement, argument: "Receita concluída. Bom apetite!")
            return
        }
        move(to: step + 1)
    }

    private func endSession() {
        store.clearCookingSession(for: recipe.id)
        CookingTimerNotifier.cancel(recipeID: recipe.id)
        dismiss()
    }

    private func refreshTimer(at date: Date) {
        guard !isFinished else { return }
        if timer.refresh(at: date) {
            saveSession()
            showTimerCompletion = true
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        }
    }

    private func toggleTimer() {
        if timer.isRunning {
            timer.pause(at: Date())
            saveSession()
            syncNotification()
        } else {
            timer.start(at: Date())
            saveSession()
            scheduleWithPermission()
        }
    }

    private func addMinute() {
        timer.add(seconds: 60, at: Date())
        saveSession()
        syncNotification()
    }

    private func resetTimer() {
        timer = CookingTimer(duration: recipe.steps[step].minutes * 60)
        saveSession()
        syncNotification()
    }

    private func saveSession() {
        guard recipe.steps.indices.contains(step) else { return }
        store.saveCookingSession(CookingSession(recipeID: recipe.id, stepIndex: step, timer: timer))
    }

    /// The first timer start may show the permission dialog, so the alert is
    /// scheduled only after the answer.
    private func scheduleWithPermission() {
        syncNotification()
        CookingTimerNotifier.requestAuthorization { _ in
            // Skip if the preparation ended while the dialog was open.
            if store.cookingSession(for: recipe.id) != nil { syncNotification() }
            refreshAlertStatus()
        }
    }

    private func refreshAlertStatus() {
        CookingTimerNotifier.authorizationStatus { alertsDenied = $0 == .denied }
    }

    /// Keeps the background notification aligned with the on-screen timer.
    private func syncNotification() {
        if timer.isRunning {
            CookingTimerNotifier.schedule(recipeID: recipe.id, recipeName: recipe.name, stepNumber: step + 1, after: timer.remaining(at: Date()))
        } else if timer.remainingSeconds > 0 || timer.duration == 0 {
            // A finished timer keeps its delivered alert on screen.
            CookingTimerNotifier.cancel(recipeID: recipe.id)
        }
    }
}
