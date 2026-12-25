import Foundation
import GameController

/// Tracks charging-to-full transitions per controller so a full-charge notification
/// is emitted once per charge cycle and never on initial connection at 100%.
public final class FullChargeTracker {
    private struct State {
        var sawCharging: Bool = false
        var notifiedFull: Bool = false
    }

    private var states: [String: State] = [:]

    public init() {}

    /// Updates tracking state for a controller and returns `true` when it has just
    /// transitioned from charging to full charge.
    public func update(id: String, batteryPercent: Int?, batteryState: GCDeviceBattery.State) -> Bool {
        var state = states[id] ?? State()
        let isAtFullLevel = (batteryState == .full) || (batteryState == .charging && batteryPercent == 100)

        if batteryState == .charging && (batteryPercent ?? 0) < 100 {
            state.sawCharging = true
            state.notifiedFull = false
            states[id] = state
            return false
        }

        if isAtFullLevel {
            let shouldNotify = state.sawCharging && !state.notifiedFull
            if shouldNotify {
                state.notifiedFull = true
            }
            states[id] = state
            return shouldNotify
        }

        // Discharging or unknown: clear charging flag; reset notifiedFull once below 98%
        // or when explicitly discharging so a subsequent recharge can notify again.
        if batteryState == .discharging {
            state.sawCharging = false
            if (batteryPercent ?? 100) < 98 {
                state.notifiedFull = false
            }
        } else {
            state.sawCharging = false
        }
        states[id] = state
        return false
    }

    public func prune(keeping activeIDs: Set<String>) {
        states = states.filter { activeIDs.contains($0.key) }
    }

    public func resetAll() {
        states.removeAll()
    }
}
