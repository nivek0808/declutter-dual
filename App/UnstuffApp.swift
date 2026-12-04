import SwiftData
import SwiftUI
import UnstuffCore

@main
struct UnstuffApp: App {
    @State private var deepLinkAction: UnstuffDeepLink?

    var body: some Scene {
        WindowGroup {
            RootView(deepLinkAction: $deepLinkAction)
                .onOpenURL { url in
                    deepLinkAction = UnstuffDeepLink.parse(url)
                }
        }
        .modelContainer(for: [UserProfile.self, DeclutteredItem.self, SkipEvent.self])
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
