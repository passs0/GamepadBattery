import Foundation
import GameController

/// Estimates remaining battery time for discharging controllers based on observed
/// level drops within the current discharging session.
public final class BatteryDrainEstimator {
    private struct Session {
        var startLevel: Float
        var startDate: Date
        var lastLevel: Float
        var lastSeenDate: Date
        var dropCount: Int
    }

    private var sessions: [String: Session] = [:]

    /// Minimum session duration (seconds) before showing an estimate.
    public let minimumElapsed: TimeInterval
    /// Minimum total battery drop (0.0...1.0) before showing an estimate.
    public let minimumDrop: Float
    /// Maximum gap between polls before assuming sleep/pause and resetting.
    public let maxPollGap: TimeInterval

    public init(
        minimumElapsed: TimeInterval = 300,
        minimumDrop: Float = 0.04,
        maxPollGap: TimeInterval = 120
    ) {
        self.minimumElapsed = minimumElapsed
        self.minimumDrop = minimumDrop
        self.maxPollGap = maxPollGap
    }

    /// Records a battery sample and returns a formatted remaining time string (e.g. "~3h 20m left")
    /// when enough discharging data has been observed, or `nil` otherwise.
    public func recordSample(
        id: String,
        level: Float?,
        state: GCDeviceBattery.State,
        at date: Date = Date()
    ) -> String? {
        guard state == .discharging, let level, level > 0 else {
            sessions.removeValue(forKey: id)
            return nil
        }

        guard var session = sessions[id] else {
            sessions[id] = Session(
                startLevel: level,
                startDate: date,
                lastLevel: level,
                lastSeenDate: date,
                dropCount: 0
            )
            return nil
        }

        // If the Mac slept or polling paused for too long, or if battery jumped up
        // unexpectedly without a charging state, start a fresh session.
        if date.timeIntervalSince(session.lastSeenDate) > maxPollGap || level > session.lastLevel + 0.02 {
            sessions[id] = Session(
                startLevel: level,
                startDate: date,
                lastLevel: level,
                lastSeenDate: date,
                dropCount: 0
            )
            return nil
        }

        if level < session.lastLevel - 0.004 {
            session.dropCount += 1
            session.lastLevel = level
        }
        session.lastSeenDate = date
        sessions[id] = session

        let elapsed = date.timeIntervalSince(session.startDate)
        let totalDrop = session.startLevel - level
        guard elapsed >= minimumElapsed, totalDrop >= minimumDrop, session.dropCount >= 1 else {
            return nil
        }

        let drainPerSecond = Double(totalDrop) / elapsed
        guard drainPerSecond > 0 else { return nil }

        let remainingSeconds = Double(level) / drainPerSecond
        // Suppress implausible estimates (> 48 hours, e.g. long idle periods)
        guard remainingSeconds <= 48 * 3600 else { return nil }

        return Self.formatRemainingTime(seconds: remainingSeconds)
    }

    public func prune(keeping activeIDs: Set<String>) {
        sessions = sessions.filter { activeIDs.contains($0.key) }
    }

    public func resetAll() {
        sessions.removeAll()
    }

    public static func formatRemainingTime(seconds: TimeInterval) -> String {
        if seconds < 60 {
            return "<1m left"
        }
        let totalMinutes = Int((seconds / 60).rounded())
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60
        if hours > 0 {
            if minutes == 0 {
                return "~\(hours)h left"
            }
            return "~\(hours)h \(minutes)m left"
        }
        return "~\(minutes)m left"
    }
}
