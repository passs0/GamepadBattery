import GamepadBatteryCore
import SwiftUI
import AppKit

public struct LowBatteryHUDView: View {
    public let controllerName: String
    public let alertType: BatteryAlertType
    public let brand: ControllerBrand
    public var onDismiss: (() -> Void)? = nil

    /// Apple official built-in 3D game controller image from CoreBluetoothUI (cached)
    private static let cachedSystemControllerImage: NSImage? = {
        let path = "/System/Library/PrivateFrameworks/CoreBluetoothUI.framework/Versions/A/Resources/Generic-GameController.png"
        return NSImage(contentsOfFile: path)
    }()

    private var systemControllerImage: NSImage? {
        Self.cachedSystemControllerImage
    }

    public init(controllerName: String, alertType: BatteryAlertType, brand: ControllerBrand, onDismiss: (() -> Void)? = nil) {
        self.controllerName = controllerName
        self.alertType = alertType
        self.brand = brand
        self.onDismiss = onDismiss
    }

    public init(controllerName: String, batteryPercent: Int, brand: ControllerBrand, onDismiss: (() -> Void)? = nil) {
        self.init(controllerName: controllerName, alertType: .lowBattery(percent: batteryPercent), brand: brand, onDismiss: onDismiss)
    }

    private var titleText: String {
        switch alertType {
        case .lowBattery:
            return "Low Battery"
        case .fullCharge:
            return "Battery Full"
        }
    }

    private var subtitleText: String {
        switch alertType {
        case .lowBattery:
            return "Plug-in soon to recharge"
        case .fullCharge:
            return "100% • Ready to unplug"
        }
    }

    private var gaugePercent: Int {
        switch alertType {
        case .lowBattery(let percent):
            return percent
        case .fullCharge:
            return 100
        }
    }

    private var gaugeColor: Color {
        switch alertType {
        case .lowBattery:
            return .red
        case .fullCharge:
            return .green
        }
    }

    public var body: some View {
        Button {
            onDismiss?()
        } label: {
            HStack(spacing: 12) {
                // Left Device Glyph (Apple built-in 3D gamepad)
                leadingIconView

                // Middle Description (Apple accessory battery typography)
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(titleText)
                        .font(.callout.weight(.semibold))
                        .foregroundColor(.primary)

                    Text(subtitleText)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: 10)

                // Right Circular Battery Gauge (Circular gauge with red arc & rounded number)
                circularGaugeView
            }
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .padding(.vertical, 8)
            .frame(width: 296, height: 52)
            .modifier(HUDGlassModifier())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var leadingIconView: some View {
        if let img = systemControllerImage {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 36, height: 26)
        } else {
            // Fallback to Apple branded squircle
            ZStack {
                RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                    .fill(brand.brandGradient)
                    .frame(width: 28, height: 28)
                Image(systemName: brand.iconName)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.white)
            }
        }
    }

    private var circularGaugeView: some View {
        let fraction = CGFloat(max(0.01, min(1.0, Double(gaugePercent) / 100.0)))

        return ZStack {
            // Circular background track ring
            Circle()
                .stroke(Color.primary.opacity(0.16), lineWidth: 2.2)
                .frame(width: 26, height: 26)

            // Remaining battery arc (Starts from 12 o'clock, sweeps clockwise)
            Circle()
                .trim(from: 0, to: fraction)
                .stroke(
                    gaugeColor,
                    style: StrokeStyle(lineWidth: 2.2, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 26, height: 26)

            // Centered battery percentage integer in SF Pro Rounded
            Text("\(gaugePercent)")
                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                .foregroundColor(.primary)
                .monospacedDigit()
        }
    }
}

// NSVisualEffectView wrapper with hardware CALayer corner radius & masking
struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material
    var blendingMode: NSVisualEffectView.BlendingMode
    var cornerRadius: CGFloat

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.wantsLayer = true
        view.layer?.cornerRadius = cornerRadius
        view.layer?.cornerCurve = .continuous
        view.layer?.masksToBounds = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.wantsLayer = true
        nsView.layer?.cornerRadius = cornerRadius
        nsView.layer?.cornerCurve = .continuous
        nsView.layer?.masksToBounds = true
    }
}

private struct HUDGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        Group {
            if #available(macOS 26.0, *) {
                content
                    .glassEffect(.regular, in: Capsule())
            } else {
                content
                    .background(
                        ZStack {
                            VisualEffectBlur(material: .hudWindow, blendingMode: .withinWindow, cornerRadius: 26)
                            Capsule()
                                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                        }
                    )
                    .clipShape(Capsule())
                    .shadow(color: Color.black.opacity(0.30), radius: 14, x: 0, y: 6)
            }
        }
        .padding(20)
    }
}
