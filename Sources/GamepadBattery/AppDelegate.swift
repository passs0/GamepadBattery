import AppKit
import Combine
import SwiftUI

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var wakeObserver: NSObjectProtocol?
    private var statusItem: NSStatusItem!
    private let statusMenu = NSMenu()
    private var menuHostingView: MenuHostingView<MenuView>?
    private var isMenuOpen = false
    private var cancellables = Set<AnyCancellable>()

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMainMenu()
        setupStatusItem()
        setupWakeObserver()
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Quit Gamepad Battery", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusMenu.delegate = self
        statusMenu.autoenablesItems = false

        let contentItem = NSMenuItem()
        let hosting = MenuHostingView(rootView: MenuView())
        hosting.fixedWidth = 300
        contentItem.view = hosting
        menuHostingView = hosting

        statusMenu.addItem(contentItem)
        statusMenu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: "Game Controller Settings…",
            action: #selector(openGameControllerSettings),
            keyEquivalent: ""
        )
        settingsItem.target = self
        statusMenu.addItem(settingsItem)

        let updatesItem = NSMenuItem(
            title: "Check for Updates…",
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        updatesItem.target = self
        statusMenu.addItem(updatesItem)

        statusMenu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: "Quit Gamepad Battery",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        statusMenu.addItem(quitItem)

        statusItem.menu = statusMenu
        updateStatusItemButton()

        let manager = ControllerManager.shared
        Publishers.CombineLatest(manager.$controllers, manager.$showPercentageInMenuBar)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _, _ in
                self?.updateStatusItemButton()
            }
            .store(in: &cancellables)
    }

    private func updateStatusItemButton() {
        guard let button = statusItem?.button else { return }
        let symbolName = isMenuOpen ? "gamecontroller.fill" : "gamecontroller"
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Game Controllers")
        image?.isTemplate = true
        button.image = image

        if let text = ControllerManager.shared.statusItemText {
            button.imagePosition = .imageLeading
            let font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
            button.attributedTitle = NSAttributedString(string: " " + text, attributes: [.font: font])
        } else {
            button.imagePosition = .imageOnly
            button.title = ""
        }
    }

    // MARK: - NSMenuDelegate

    public func menuNeedsUpdate(_ menu: NSMenu) {
        ControllerManager.shared.refreshControllers()
        menuHostingView?.updateFittingSize()
    }

    public func menuWillOpen(_ menu: NSMenu) {
        isMenuOpen = true
        updateStatusItemButton()
    }

    public func menuDidClose(_ menu: NSMenu) {
        isMenuOpen = false
        updateStatusItemButton()
    }

    // MARK: - Actions

    @objc private func openGameControllerSettings() {
        let extensionID =
            Bundle(path: "/System/Library/ExtensionKit/Extensions/GameControllerMacSettings.appex")?.bundleIdentifier
            ?? "com.apple.Game-Controllers-Settings.extension"

        if let url = URL(string: "x-apple.systempreferences:\(extensionID)") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func checkForUpdates() {
        UpdateChecker.check(repo: "passs0/gamepad-battery", appName: "Gamepad Battery")
    }

    private func setupWakeObserver() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                ControllerManager.shared.handleSystemWake()
            }
        }
    }

    deinit {
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
    }
}

private final class MenuHostingView<Content: View>: NSHostingView<Content> {
    var fixedWidth: CGFloat = 300

    override func layout() {
        super.layout()
        updateFittingSize()
    }

    func updateFittingSize() {
        let fitting = fittingSize
        let targetSize = NSSize(width: fixedWidth, height: ceil(fitting.height))
        if abs(frame.size.width - targetSize.width) > 0.5 || abs(frame.size.height - targetSize.height) > 0.5 {
            setFrameSize(targetSize)
        }
    }
}
