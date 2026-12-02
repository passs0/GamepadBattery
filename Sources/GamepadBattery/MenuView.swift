import SwiftUI
import ServiceManagement

public struct MenuView: View {
    @ObservedObject var manager = ControllerManager.shared
    @State private var launchAtLogin: Bool = (SMAppService.mainApp.status == .enabled)
    public var previewControllers: [ControllerDevice]? = nil
    public var onDismiss: (() -> Void)? = nil

    private var activeControllers: [ControllerDevice] {
        previewControllers ?? manager.controllers
    }

    public init(previewControllers: [ControllerDevice]? = nil, onDismiss: (() -> Void)? = nil) {
        self.previewControllers = previewControllers
        self.onDismiss = onDismiss
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            Text("Game Controllers")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)

            InsetDivider()

            // Controllers List or Empty State
            ScrollView(showsIndicators: activeControllers.count > 3) {
                VStack(alignment: .leading, spacing: 2) {
                    if activeControllers.isEmpty {
                        emptyStateView
                    } else {
                        ForEach(activeControllers) { controller in
                            controllerRow(controller)
                        }
                    }
                }
                .padding(.vertical, 6)
            }
            .frame(maxHeight: 180)
            .padding(.horizontal, 6)

            InsetDivider()

            // Options (Text-first Apple Control Center rhythm)
            VStack(alignment: .leading, spacing: 2) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Low Battery Alert")
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)

                        Spacer()

                        Text("\(manager.lowBatteryThreshold)%")
                            .font(.system(size: 12, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }

                    Slider(
                        value: Binding(
                            get: { Double(manager.lowBatteryThreshold) },
                            set: { manager.lowBatteryThreshold = Int($0) }
                        ),
                        in: 5...35,
                        step: 5
                    )
                    .controlSize(.small)
                    .accessibilityLabel("Low Battery Alert Threshold")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                CompactToggleRow(
                    title: "Show Percentage",
                    isOn: $manager.showPercentageInMenuBar
                )

                CompactToggleRow(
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
            .padding(.horizontal, 6)
            .padding(.vertical, 5)

            InsetDivider()

            // Footer Actions (Unified Control Center rhythm)
            VStack(alignment: .leading, spacing: 2) {
                CompactActionRow(title: "Game Controller Settings…") {
                    onDismiss?()
                    openGameControllerSettings()
                }

                CompactActionRow(title: "Check for Updates…") {
                    onDismiss?()
                    UpdateChecker.check(repo: "passs0/GamepadBattery", appName: "Gamepad Battery")
                }

                InsetDivider()
                    .padding(.vertical, 3)

                CompactActionRow(title: "Quit Gamepad Battery") {
                    NSApplication.shared.terminate(nil)
                } accessory: {
                    Text("⌘Q")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 5)
            .padding(.bottom, 8)
        }
        .frame(width: 276)
        .modifier(MenuGlassModifier())
        .onAppear {
            manager.refreshControllers()
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    // MARK: - Controller Row
    private func controllerRow(_ controller: ControllerDevice) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.11))
                    .frame(width: 26, height: 26)

                Image(systemName: controller.brand.iconName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text(controller.name)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Image(systemName: controller.batterySymbolName)
                        .font(.system(size: 10.5))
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

            Spacer(minLength: 6)

            if let percent = controller.batteryPercent {
                Text("\(percent)%")
                    .font(.system(size: 12.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(controller.isLowBattery ? .red : .secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    // MARK: - Empty State
    private var emptyStateView: some View {
        Text("No Controllers Connected")
            .font(.system(size: 12.5))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
    }

    private func openGameControllerSettings() {
        let extensionID =
            Bundle(path: "/System/Library/ExtensionKit/Extensions/GameControllerMacSettings.appex")?.bundleIdentifier
            ?? "com.apple.Game-Controllers-Settings.extension"

        if let url = URL(string: "x-apple.systempreferences:\(extensionID)") {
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

private struct CompactActionRow<Accessory: View>: View {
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
            .padding(.vertical, 5.5)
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

private struct CompactToggleRow: View {
    let title: String
    @Binding var isOn: Bool

    @State private var isHovered = false

    var body: some View {
        HStack {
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
        .padding(.vertical, 3.5)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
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
        Group {
            if #available(macOS 26.0, *) {
                content
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else {
                content
                    .background(
                        ZStack {
                            VisualEffectBlur(material: .menu, blendingMode: .behindWindow, cornerRadius: 18)
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: Color.black.opacity(0.28), radius: 14, x: 0, y: 6)
            }
        }
        .padding(20)
    }
}
