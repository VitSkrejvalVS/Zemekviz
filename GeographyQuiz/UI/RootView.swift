import SwiftUI

struct RootView: View {
    @StateObject private var model = AppViewModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            switch model.screen {
            case .menu: MainMenuView(model: model)
            case .quiz:
                let id = model.session?.question?.id
                Group {
                    if model.session?.mapInteraction == .tapMap { MapTapQuizView(model: model) }
                    else if model.session?.question?.mode.isMapQuiz == true { CountryQuizView(model: model) }
                    else { QuizView(model: model) }
                }
                .task(id: id) {
                    if let id, !Task.isCancelled { model.questionPresented(id) }
                }
            case .results: ResultsView(model: model)
            case .profile: ProfileView(model: model)
            case .mountainStudy: MountainStudyView(model: model)
            }
        }
        .animation(reduceMotion || model.screen == .quiz ? nil : .easeInOut(duration: 0.2), value: model.screen)
        .onChange(of: scenePhase, initial: true) { _, phase in
            model.sceneFocusChanged(active: phase == .active)
        }
        .alert("Hru se nepodařilo zpracovat", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("Zavřít", role: .cancel) { model.error = nil }
            Button("Zkusit znovu") { model.reload() }
        } message: { Text(model.error ?? "") }
    }
}
