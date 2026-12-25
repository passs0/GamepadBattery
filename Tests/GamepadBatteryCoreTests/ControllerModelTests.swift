import XCTest
@testable import GamepadBatteryCore

final class ControllerModelTests: XCTestCase {
    func testBrandDetection() {
        XCTAssertEqual(ControllerDevice.detectBrand(name: "DualSense Wireless Controller", category: ""), .playStation)
        XCTAssertEqual(ControllerDevice.detectBrand(name: "Xbox Wireless Controller", category: ""), .xbox)
        XCTAssertEqual(ControllerDevice.detectBrand(name: "Nintendo Switch Pro Controller", category: ""), .nintendo)
        XCTAssertEqual(ControllerDevice.detectBrand(name: "8BitDo Pro 2", category: "Gamepad"), .generic)
    }

    func testBatteryFormattingAndSymbols() {
        let charging = ControllerDevice(
            id: "1",
            name: "DualSense",
            category: "Gamepad",
            brand: .playStation,
            batteryLevel: 0.42,
            batteryState: .charging,
            isAttachedToDevice: false
        )
        XCTAssertEqual(charging.batteryPercent, 42)
        XCTAssertEqual(charging.batterySymbolName, "battery.100percent.bolt")
        XCTAssertTrue(charging.batteryStatusText.contains("Charging"))

        let low = ControllerDevice(
            id: "2",
            name: "Xbox",
            category: "Gamepad",
            brand: .xbox,
            batteryLevel: 0.10,
            batteryState: .discharging,
            isAttachedToDevice: false
        )
        XCTAssertEqual(low.batterySymbolName, "battery.0percent")
        XCTAssertEqual(low.batteryStatusText, "Connected - Battery 10%")

        let withEstimate = ControllerDevice(
            id: "3",
            name: "DualSense",
            category: "Gamepad",
            brand: .playStation,
            batteryLevel: 0.80,
            batteryState: .discharging,
            isAttachedToDevice: false,
            estimatedRemainingTime: "~3h 20m left"
        )
        XCTAssertEqual(withEstimate.batteryStatusText, "Connected - Battery 80% (~3h 20m left)")
    }

    func testDrainEstimatorRequiresWindowAndDrop() {
        let estimator = BatteryDrainEstimator(minimumElapsed: 300, minimumDrop: 0.04, maxPollGap: 120)
        let t0 = Date(timeIntervalSince1970: 1_000_000)

        // Initial sample -> nil
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.90, state: .discharging, at: t0))

        // Too soon (60s) even with a drop -> nil
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.85, state: .discharging, at: t0.addingTimeInterval(60)))

        // Still within 5 min -> nil
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.85, state: .discharging, at: t0.addingTimeInterval(180)))
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.85, state: .discharging, at: t0.addingTimeInterval(290)))

        // Keep polling within maxPollGap up to 10 min (600s)
        _ = estimator.recordSample(id: "pad1", level: 0.82, state: .discharging, at: t0.addingTimeInterval(400))
        _ = estimator.recordSample(id: "pad1", level: 0.82, state: .discharging, at: t0.addingTimeInterval(510))

        // At 10 min (600s), total drop = 0.10 (10%) from 0.90 -> 0.80
        // Rate = 0.10 / 600s; remaining = 0.80 / (0.10 / 600) = 4800s = 80m = ~1h 20m left
        let est = estimator.recordSample(id: "pad1", level: 0.80, state: .discharging, at: t0.addingTimeInterval(600))
        XCTAssertEqual(est, "~1h 20m left")
    }

    func testDrainEstimatorResetsOnChargeAndSleep() {
        let estimator = BatteryDrainEstimator(minimumElapsed: 300, minimumDrop: 0.04, maxPollGap: 120)
        let t0 = Date(timeIntervalSince1970: 2_000_000)

        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.90, state: .discharging, at: t0))
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.85, state: .discharging, at: t0.addingTimeInterval(60)))

        // Sleep gap (> 120s) resets session
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.80, state: .discharging, at: t0.addingTimeInterval(600)))

        // Charging resets session
        XCTAssertNil(estimator.recordSample(id: "pad1", level: 0.80, state: .charging, at: t0.addingTimeInterval(606)))
    }

    func testDrainEstimatorFormatting() {
        XCTAssertEqual(BatteryDrainEstimator.formatRemainingTime(seconds: 30), "<1m left")
        XCTAssertEqual(BatteryDrainEstimator.formatRemainingTime(seconds: 2700), "~45m left")
        XCTAssertEqual(BatteryDrainEstimator.formatRemainingTime(seconds: 7200), "~2h left")
        XCTAssertEqual(BatteryDrainEstimator.formatRemainingTime(seconds: 5400), "~1h 30m left")
    }

    func testFullChargeTrackerTransitions() {
        let tracker = FullChargeTracker()

        // Already full on connect -> should NOT notify
        XCTAssertFalse(tracker.update(id: "pad1", batteryPercent: 100, batteryState: .full))

        // Discharging -> should NOT notify
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 80, batteryState: .discharging))

        // Charging at 80% -> 95% -> 100% full -> SHOULD notify once
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 80, batteryState: .charging))
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 95, batteryState: .charging))
        XCTAssertTrue(tracker.update(id: "pad2", batteryPercent: 100, batteryState: .full))

        // Subsequent polls while still full -> should NOT notify again
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 100, batteryState: .full))
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 100, batteryState: .charging))

        // Unplug and drain below 98%, then recharge -> SHOULD notify again
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 95, batteryState: .discharging))
        XCTAssertFalse(tracker.update(id: "pad2", batteryPercent: 96, batteryState: .charging))
        XCTAssertTrue(tracker.update(id: "pad2", batteryPercent: 100, batteryState: .charging))
    }
}
