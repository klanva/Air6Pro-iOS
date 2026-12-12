import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

#if canImport(UIKit)
final class Air6ProAppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let shortcutItem = options.shortcutItem {
            Task { @MainActor in
                Air6ProViewModel.shared.handleQuickAction(type: shortcutItem.type)
            }
        }
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = Air6ProSceneDelegate.self
        return config
    }
}

final class Air6ProSceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        Task { @MainActor in
            Air6ProViewModel.shared.handleQuickAction(type: shortcutItem.type)
        }
        completionHandler(true)
    }
}
#endif

@main
struct Air6ProApp: App {
#if canImport(UIKit)
    @UIApplicationDelegateAdaptor(Air6ProAppDelegate.self) private var appDelegate
#endif
    @State private var viewModel = Air6ProViewModel.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Air6ProRootView(viewModel: viewModel)
                .onAppear {
                    viewModel.startIfNeeded()
                }
                .onOpenURL { url in
                    viewModel.handleDeepLink(url)
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        viewModel.onSceneBecameActive()
                    }
                }
        }
    }
}
