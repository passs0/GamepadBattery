import SwiftUI

@main
struct GamepadBatteryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var manager = ControllerManager.shared
    @State private var isMenuOpen = false

    var body: some Scene {
        MenuBarExtra {
            MenuView()
                .onAppear {
                    isMenuOpen = true
                    ControllerManager.shared.refreshControllers()
                }
                .onDisappear {
                    isMenuOpen = false
                }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: isMenuOpen ? "gamecontroller.fill" : "gamecontroller")
                if let text = manager.statusItemText {
                    Text(text)
                        .monospacedDigit()
                }
            }
            .accessibilityLabel("Game Controllers")
        }
        .menuBarExtraStyle(.window)
    }
}
