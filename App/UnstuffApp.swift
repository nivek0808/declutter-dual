import SwiftData
import SwiftUI
import UnstuffCore

@main
struct UnstuffApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @State private var deepLinkAction: UnstuffDeepLink?

    var body: some Scene {
        WindowGroup {
            RootView(deepLinkAction: $deepLinkAction)
                .onOpenURL { url in
                    deepLinkAction = UnstuffDeepLink.parse(url)
                }
                .onAppear {
                    SoundEngine.shared.handleScenePhase(.active)
                    ScreenTimeBridge.shared.refreshStatus()
                }
        }
        .modelContainer(for: [UserProfile.self, DeclutteredItem.self, SkipEvent.self])
        .onChange(of: scenePhase) { _, newPhase in
            SoundEngine.shared.handleScenePhase(newPhase)
            if newPhase == .active {
                ScreenTimeBridge.shared.refreshStatus()
            }
        }
    }
}

enum UnstuffDeepLink: Equatable {
    case capture
    case skipTax
    case receipt

    static func parse(_ url: URL) -> UnstuffDeepLink? {
        guard url.scheme?.lowercased() == "unstuff" else { return nil }
        switch url.host?.lowercased() {
        case "capture": return .capture
        case "skip": return .skipTax
        case "receipt": return .receipt
        default: return nil
        }
    }
}
