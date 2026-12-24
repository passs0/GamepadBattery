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
    }
}
