import SwiftUI

struct RootView: View {
    @StateObject private var model = AppViewModel()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            Palette.background.ignoresSafeArea()
            switch model.screen {
            case .menu: MainMenuView(model: model)
            case .quiz:
                if model.session?.question?.mode.isMapQuiz == true { CountryQuizView(model:model) }
                else { QuizView(model:model) }
            case .results: ResultsView(model: model)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: model.screen)
        .alert("Hru se nepodařilo připravit", isPresented: Binding(get: { model.error != nil }, set: { if !$0 { model.error = nil } })) {
            Button("Zavřít", role: .cancel) { model.error = nil }
            Button("Zkusit znovu") { model.reload() }
        } message: { Text(model.error ?? "") }
    }
}
