import SwiftUI

@main
struct MinecraftCloneApp: App {
    var body: some Scene {
        WindowGroup {
            GameViewRepresentable()
                .ignoresSafeArea()
                .statusBarHidden(true)
        }
    }
}

struct GameViewRepresentable: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> GameViewController {
        GameViewController()
    }

    func updateUIViewController(_ vc: GameViewController, context: Context) {}
}
