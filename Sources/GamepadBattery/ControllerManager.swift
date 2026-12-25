import GamepadBatteryCore
import Foundation
import GameController
import SwiftUI

@MainActor
public final class ControllerManager: ObservableObject {
    public static let shared = ControllerManager()

    @Published public private(set) var controllers: [ControllerDevice] = []
    @Published public var lowBatteryThreshold: Int {
        didSet {
            UserDefaults.standard.set(lowBatteryThreshold, forKey: "lowBatteryThreshold")
            refreshControllers()
        }
    }
    @Published public var showPercentageInMenuBar: Bool {
        didSet {
            UserDefaults.standard.set(showPercentageInMenuBar, forKey: "showPercentageInMenuBar")
        }
    }
    @Published public var notifyWhenFull: Bool {
        didSet {
            UserDefaults.standard.set(notifyWhenFull, forKey: "notifyWhenFull")
        }
    }

    private var pollTimer: Timer?
    private var connectObserver: NSObjectProtocol?
    private var disconnectObserver: NSObjectProtocol?
    private var alertedControllerIDs: Set<String> = []
    private let drainEstimator = BatteryDrainEstimator()
    private let fullChargeTracker = FullChargeTracker()

    private init() {
        let savedThreshold = UserDefaults.standard.integer(forKey: "lowBatteryThreshold")
        self.lowBatteryThreshold = savedThreshold > 0 ? savedThreshold : 20
        self.showPercentageInMenuBar = UserDefaults.standard.bool(forKey: "showPercentageInMenuBar")
        self.notifyWhenFull = UserDefaults.standard.object(forKey: "notifyWhenFull") as? Bool ?? true

        setupObservers()
        startDiscovery()
        refreshControllers()
    }

    deinit {
        pollTimer?.invalidate()
        if let connectObserver {
            NotificationCenter.default.removeObserver(connectObserver)
        }
        if let disconnectObserver {
            NotificationCenter.default.removeObserver(disconnectObserver)
        }
    }

    private func setupObservers() {
        connectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidConnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshControllers()
            }
        }

        disconnectObserver = NotificationCenter.default.addObserver(
            forName: .GCControllerDidDisconnect,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshControllers()
            }
        }
    }

    private func updatePollTimer(hasControllers: Bool) {
        if hasControllers {
            guard pollTimer == nil else { return }
            let timer = Timer.scheduledTimer(withTimeInterval: 6.0, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    self?.refreshControllers()
                }
            }
            timer.tolerance = 1.0
            pollTimer = timer
        } else {
            pollTimer?.invalidate()
            pollTimer = nil
        }
    }

    public func startDiscovery() {
        GCController.startWirelessControllerDiscovery()
    }

    public func handleSystemWake() {
        drainEstimator.resetAll()
        refreshControllers()
        startDiscovery()
    }

    public func refreshControllers() {
        let gcList = GCController.controllers()
        var updated: [ControllerDevice] = []
        var activeIDs: Set<String> = []

        for (index, c) in gcList.enumerated() {
            let name = c.vendorName ?? "Wireless Game Controller"
            let category = c.productCategory
            let brand = ControllerDevice.detectBrand(name: name, category: category)
            let id = "\(name)_\(index)"
            activeIDs.insert(id)

            let level = c.battery?.batteryLevel
            let state = c.battery?.batteryState ?? .unknown
            let estimatedRemaining = drainEstimator.recordSample(id: id, level: level, state: state)

            let device = ControllerDevice(
                id: id,
                name: name,
                category: category,
                brand: brand,
                batteryLevel: level,
                batteryState: state,
                isAttachedToDevice: c.isAttachedToDevice,
                estimatedRemainingTime: estimatedRemaining
            )
            updated.append(device)

            checkLowBattery(for: device)
            checkFullCharge(for: device)
        }

        drainEstimator.prune(keeping: activeIDs)
        fullChargeTracker.prune(keeping: activeIDs)

        if updated != self.controllers {
            self.controllers = updated
        }
        updatePollTimer(hasControllers: !updated.isEmpty)
    }

    private func checkLowBattery(for device: ControllerDevice) {
        guard let percent = device.batteryPercent else { return }

        // If charging, full, or above threshold, clear alerted flag
        if device.isCharging || device.isFull || percent > lowBatteryThreshold {
            alertedControllerIDs.remove(device.id)
            return
        }

        // If discharging and percent <= threshold
        if percent <= lowBatteryThreshold && !alertedControllerIDs.contains(device.id) {
            alertedControllerIDs.insert(device.id)
            LowBatteryHUDController.shared.show(
                controllerName: device.name,
                alertType: .lowBattery(percent: percent),
                brand: device.brand
            )
        }
    }

    private func checkFullCharge(for device: ControllerDevice) {
        let transitionedToFull = fullChargeTracker.update(
            id: device.id,
            batteryPercent: device.batteryPercent,
            batteryState: device.batteryState
        )
        if transitionedToFull && notifyWhenFull {
            LowBatteryHUDController.shared.show(
                controllerName: device.name,
                alertType: .fullCharge,
                brand: device.brand
            )
        }
    }

    public var statusItemText: String? {
        guard showPercentageInMenuBar, let first = controllers.first, let percent = first.batteryPercent else {
            return nil
        }
        return "\(percent)%"
    }

    public var statusItemTooltip: String {
        if controllers.isEmpty {
            return "Game Controllers (None connected)"
        }
        let list = controllers.map { dev in
            if let p = dev.batteryPercent {
                if let est = dev.estimatedRemainingTime {
                    return "\(dev.name): \(p)% (\(est))"
                }
                return "\(dev.name): \(p)%"
            } else {
                return dev.name
            }
        }.joined(separator: "\n")
        return "Connected Game Controllers:\n\(list)"
    }
}
