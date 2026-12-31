import SwiftUI
import UIKit

@main
struct MinecraftCloneApp: App {
    var body: some Scene {
        WindowGroup {
            MainMenuView()
        }
    }
}

struct GameViewRepresentable: UIViewControllerRepresentable {
    let onExit: () -> Void

    func makeUIViewController(context: Context) -> GameViewController {
        let controller = GameViewController()
        controller.onExit = onExit
        return controller
    }

    func updateUIViewController(_ vc: GameViewController, context: Context) {}
}
