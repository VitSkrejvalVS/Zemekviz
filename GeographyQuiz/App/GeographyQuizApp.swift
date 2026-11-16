import SwiftUI

@main
struct GeographyQuizApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .frame(width: testWindowWidth, height: testWindowHeight)
                .foregroundStyle(Palette.ink)
                .tint(Palette.highlight).environment(\.locale, Locale(identifier: "cs_CZ"))
        }
    }
    private var testWindowWidth: CGFloat? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--narrow-window") { return 390 }
        #endif
        return nil
    }
    private var testWindowHeight: CGFloat? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--narrow-window") { return 720 }
        #endif
        return nil
    }
}
