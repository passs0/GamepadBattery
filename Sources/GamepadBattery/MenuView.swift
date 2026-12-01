import SwiftUI
import ServiceManagement

public struct MenuView: View {
    @ObservedObject var manager = ControllerManager.shared
    @State private var launchAtLogin: Bool = (SMAppService.mainApp.status == .enabled)
    public var previewControllers: [ControllerDevice]? = nil

    private var activeControllers: [ControllerDevice] {
        previewControllers ?? manager.controllers
    }

    public init(previewControllers: [ControllerDevice]? = nil) {
        self.previewControllers = previewControllers
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title Header (Apple Control Center popout style)
            Text("Game Controllers")
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 10)

            InsetDivider()

            // Connected Controllers or Empty Status
            ScrollView(showsIndicators: activeControllers.count > 3) {
                VStack(alignment: .leading, spacing: 4) {
                    if activeControllers.isEmpty {
                        emptyStateView
                    } else {
                        ForEach(activeControllers) { controller in
                            controllerRow(controller)
                        }
                    }
                }
                .padding(.vertical, 8)
            }
            .frame(maxHeight: 200)
            .padding(.horizontal, 8)

            InsetDivider()

            // Preferences Section (Matches Apple "Energy Mode" section header + circular badges)
            VStack(alignment: .leading, spacing: 2) {
                Text("Preferences")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.top, 6)
                    .padding(.bottom, 4)

                ControlCenterToggleRow(
                    icon: "percent",
                    title: "Show Battery Percentage",
                    isOn: $manager.showPercentageInMenuBar
                )

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 10) {
                        ControlCenterBadge(icon: "battery.25")

                        Text("Low Battery Alert")
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)

                        Spacer()

                        Text("\(manager.lowBatteryThreshold)%")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(Color.primary.opacity(0.10))
                            .clipShape(Capsule())
                    }

                    HStack(spacing: 8) {
                        Text("5%")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary.opacity(0.7))

                        Slider(
                            value: Binding(
                                get: { Double(manager.lowBatteryThreshold) },
                                set: { manager.lowBatteryThreshold = Int($0) }
                            ),
                            in: 5...35,
                            step: 5
                        )
                        .controlSize(.small)

                        Text("35%")
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary.opacity(0.7))
                    }
                    .padding(.leading, 38)
                    .padding(.trailing, 2)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                ControlCenterToggleRow(
                    icon: "arrow.up.right",
                    title: "Open at Login",
                    isOn: Binding(
                        get: { launchAtLogin },
                        set: { newValue in
                            launchAtLogin = newValue
                            setLaunchAtLogin(enabled: newValue)
                        }
                    )
                )
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)

            InsetDivider()

            // Footer Actions (Matches Apple "Battery Settings..." bottom row)
            VStack(alignment: .leading, spacing: 2) {
                ControlCenterActionRow(title: "Game Controller Settings…") {
                    openGameControllerSettings()
                }

                ControlCenterActionRow(title: "Quit Gamepad Battery") {
                    NSApplication.shared.terminate(nil)
                } accessory: {
                    Text("⌘Q")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary.opacity(0.75))
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(width: 300)
        .modifier(MenuGlassModifier())
        .onAppear {
            manager.refreshControllers()
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    // MARK: - Controller Row
    private func controllerRow(_ controller: ControllerDevice) -> some View {
        HStack(spacing: 10) {
            ControlCenterBadge(icon: controller.brand.iconName)

            VStack(alignment: .leading, spacing: 2) {
                Text(controller.name)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: controller.batterySymbolName)
                        .font(.system(size: 11))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(
                            controller.isLowBattery ? .red :
                            (controller.isCharging ? .green : .secondary)
                        )

                    Text(controller.isCharging ? "Charging" : "Connected")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if let percent = controller.batteryPercent {
                Text("\(percent)%")
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundStyle(controller.isLowBattery ? .red : .secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Empty State (Understated Apple status text)
    private var emptyStateView: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("No Controllers Connected")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)

            Text("Connect via Bluetooth or USB")
                .font(.system(size: 12))
                .foregroundStyle(.secondary.opacity(0.75))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
    }

    private func openGameControllerSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Game-Controllers-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    private func setLaunchAtLogin(enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to update launch at login: \(error)")
        }
    }
}

// MARK: - Apple Control Center Popout Components

private struct InsetDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.12))
            .frame(height: 0.5)
            .padding(.horizontal, 14)
    }
}

private struct ControlCenterBadge: View {
    let icon: String

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.primary.opacity(0.12))
                .frame(width: 28, height: 28)

            Image(systemName: icon)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.primary)
        }
    }
}

private struct ControlCenterActionRow<Accessory: View>: View {
    let title: String
    let action: () -> Void
    let accessory: () -> Accessory

    @State private var isHovered = false

    init(
        title: String,
        action: @escaping () -> Void,
        @ViewBuilder accessory: @escaping () -> Accessory = { EmptyView() }
    ) {
        self.title = title
        self.action = action
        self.accessory = accessory
    }

    var body: some View {
        Button(action: action) {
            HStack {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundStyle(.primary)

                Spacer()

                accessory()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isHovered ? Color.primary.opacity(0.09) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct ControlCenterToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            ControlCenterBadge(icon: icon)

            Text(title)
                .font(.system(size: 13))
                .foregroundStyle(.primary)

            Spacer()

            Toggle("", isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
                .accessibilityLabel(title)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.09) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

private struct MenuGlassModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        } else {
            content
                .background(
                    ZStack {
                        VisualEffectBlur(material: .menu, blendingMode: .behindWindow, cornerRadius: 22)
                        RoundedRectangle(cornerRadius: 22, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }
}
