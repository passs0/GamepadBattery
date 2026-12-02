import AppKit
import SwiftUI
import Combine

private final class MenuPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var menuPanel: MenuPanel!
    private var hostingController: NSHostingController<MenuView>!
    private var globalEventMonitor: Any?
    private var localEventMonitor: Any?
    private var wakeObserver: NSObjectProtocol?
    private var appActivateObserver: NSObjectProtocol?
    private var resignKeyObserver: NSObjectProtocol?
    private var cancellables = Set<AnyCancellable>()
    private var normalImage: NSImage?
    private var activeImage: NSImage?
    private var isMenuOpen = false

    public func applicationDidFinishLaunching(_ notification: Notification) {
        setupMainMenu()
        setupStatusItem()
        setupMenuPanel()
        setupBindings()
    }

    private func symbolImage(named symbolName: String) -> NSImage? {
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 14.5, weight: .regular)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "Game Controllers")?
            .withSymbolConfiguration(symbolConfig)
        image?.isTemplate = true
        return image
    }

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        let updateItem = NSMenuItem(title: "Check for Updates…", action: #selector(checkForUpdates), keyEquivalent: "")
        updateItem.target = self
        appMenu.addItem(updateItem)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit Gamepad Battery", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)

        let windowMenuItem = NSMenuItem()
        let windowMenu = NSMenu(title: "Window")
        windowMenu.addItem(withTitle: "Close", action: #selector(handleCloseShortcut(_:)), keyEquivalent: "w")
        windowMenuItem.submenu = windowMenu
        mainMenu.addItem(windowMenuItem)

        NSApp.mainMenu = mainMenu
    }

    @objc private func checkForUpdates() {
        UpdateChecker.check(repo: "passs0/GamepadBattery", appName: "Gamepad Battery")
    }

    @objc private func handleCloseShortcut(_ sender: AnyObject?) {
        if isMenuOpen {
            closeMenuPanel()
        }
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        normalImage = symbolImage(named: "gamecontroller")
        activeImage = symbolImage(named: "gamecontroller.fill")

        if let button = statusItem.button {
            button.image = normalImage
            button.alternateImage = activeImage
            button.imagePosition = .imageLeft
            button.target = self
            button.action = #selector(toggleMenuPanel(_:))
            button.toolTip = ControllerManager.shared.statusItemTooltip
        }
    }

    private func setupMenuPanel() {
        hostingController = NSHostingController(rootView: MenuView(onDismiss: { [weak self] in
            self?.closeMenuPanel()
        }))
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        let size = hostingController.view.fittingSize

        let panel = MenuPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.contentViewController = hostingController

        self.menuPanel = panel
    }

    private func setupBindings() {
        ControllerManager.shared.$controllers
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateStatusItem()
                if self?.isMenuOpen == true {
                    self?.resizeAndPositionPanel()
                }
            }
            .store(in: &cancellables)

        ControllerManager.shared.$showPercentageInMenuBar
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateStatusItem()
            }
            .store(in: &cancellables)

        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                ControllerManager.shared.refreshControllers()
                ControllerManager.shared.startDiscovery()
            }
        }

        appActivateObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                if self?.isMenuOpen == true {
                    self?.closeMenuPanel()
                }
            }
        }

        resignKeyObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didResignKeyNotification,
            object: menuPanel,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                if self?.isMenuOpen == true {
                    self?.closeMenuPanel()
                }
            }
        }
    }

    private func updateStatusItemImage(isActive: Bool) {
        guard let button = statusItem.button else { return }
        button.image = isActive ? activeImage : normalImage
    }

    private func updateStatusItem() {
        guard let button = statusItem.button else { return }

        button.toolTip = ControllerManager.shared.statusItemTooltip
        updateStatusItemImage(isActive: isMenuOpen)

        if let text = ControllerManager.shared.statusItemText {
            button.title = " \(text)"
        } else {
            button.title = ""
        }
    }

    @objc private func toggleMenuPanel(_ sender: AnyObject?) {
        if isMenuOpen {
            closeMenuPanel()
        } else {
            showMenuPanel()
        }
    }

    private func resizeAndPositionPanel() {
        guard let button = statusItem.button,
              let buttonWindow = button.window else { return }

        hostingController.view.layoutSubtreeIfNeeded()
        let size = hostingController.view.fittingSize

        let buttonRectInWindow = button.convert(button.bounds, to: nil)
        let buttonScreenRect = buttonWindow.convertToScreen(buttonRectInWindow)
        let screenFrame = buttonWindow.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? .zero

        // Leading-aligned with the status item's left edge (accounting for 20pt glass shadow padding),
        // clamped cleanly inside the visible screen bounds.
        let glassPad: CGFloat = 20
        let visibleWidth = size.width - glassPad * 2
        let clampedVisibleX = max(screenFrame.minX + 8, min(buttonScreenRect.minX, screenFrame.maxX - visibleWidth - 8))
        let targetX = clampedVisibleX - glassPad
        let targetY = buttonScreenRect.minY - size.height + glassPad - 6

        menuPanel.setFrame(NSRect(x: round(targetX), y: round(targetY), width: size.width, height: size.height), display: true)
    }

    private func showMenuPanel() {
        guard let button = statusItem.button else { return }
        ControllerManager.shared.refreshControllers()

        isMenuOpen = true
        updateStatusItemImage(isActive: true)
        button.highlight(true)

        resizeAndPositionPanel()
        menuPanel.alphaValue = 0.0
        menuPanel.makeKeyAndOrderFront(nil)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            menuPanel.animator().alphaValue = 1.0
        }

        startEventMonitors()
    }

    private func closeMenuPanel() {
        guard isMenuOpen else { return }
        isMenuOpen = false
        stopEventMonitors()

        updateStatusItemImage(isActive: false)
        statusItem.button?.highlight(false)

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.10
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            menuPanel.animator().alphaValue = 0.0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                if self?.isMenuOpen == false {
                    self?.menuPanel.orderOut(nil)
                }
            }
        })
    }

    private func startEventMonitors() {
        if globalEventMonitor == nil {
            globalEventMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
                Task { @MainActor in
                    guard let self = self, self.isMenuOpen else { return }
                    let mouseLocation = NSEvent.mouseLocation
                    // Ignore clicks inside the visible glass area (exclude 20pt shadow padding) or on the status item button
                    let visiblePanelFrame = self.menuPanel.frame.insetBy(dx: 20, dy: 20)
                    if visiblePanelFrame.contains(mouseLocation) { return }
                    if let button = self.statusItem.button, let btnWin = button.window {
                        let btnRect = btnWin.convertToScreen(button.convert(button.bounds, to: nil))
                        if btnRect.contains(mouseLocation) { return }
                    }
                    self.closeMenuPanel()
                }
            }
        }

        if localEventMonitor == nil {
            localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
                if event.keyCode == 53 { // Escape
                    Task { @MainActor in
                        self?.closeMenuPanel()
                    }
                    return nil
                }
                return event
            }
        }
    }

    private func stopEventMonitors() {
        if let monitor = globalEventMonitor {
            NSEvent.removeMonitor(monitor)
            globalEventMonitor = nil
        }
        if let monitor = localEventMonitor {
            NSEvent.removeMonitor(monitor)
            localEventMonitor = nil
        }
    }

    deinit {
        if let monitor = globalEventMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let monitor = localEventMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver)
        }
        if let appActivateObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(appActivateObserver)
        }
        if let resignKeyObserver {
            NotificationCenter.default.removeObserver(resignKeyObserver)
        }
    }
}
