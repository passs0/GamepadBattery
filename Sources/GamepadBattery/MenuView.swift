import GamepadBatteryCore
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
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .padding(.top, 12)
                .padding(.bottom, 8)

            InsetDivider()

            // Controllers List or Empty State
            Group {
                if activeControllers.count > 3 {
                    ScrollView {
                        controllersListContent
                    }
                    .frame(maxHeight: 180)
                } else {
                    controllersListContent
                }
            }
            .padding(.horizontal, 6)

            InsetDivider()

            // Options (Text-first Apple Control Center rhythm)
            VStack(alignment: .leading, spacing: 2) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text("Low Battery Alert")
                            .font(.body)
                            .foregroundStyle(.primary)

                        Spacer()

                        Text("\(manager.lowBatteryThreshold)%")
                            .font(.subheadline.weight(.medium).monospacedDigit())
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
                    .controlSize(.regular)
                    .accessibilityLabel("Low Battery Alert Threshold")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)

                CompactToggleRow(
                    title: "Full Charge Alert",
                    isOn: $manager.notifyWhenFull
                )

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
                    UpdateChecker.check(repo: "passs0/gamepad-battery", appName: "Gamepad Battery")
                }

                InsetDivider()
                    .padding(.vertical, 3)

                CompactActionRow(title: "Quit Gamepad Battery") {
                    NSApplication.shared.terminate(nil)
                } accessory: {
                    Text("⌘Q")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.tertiary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 5)
            .padding(.bottom, 8)
        }
        .frame(width: 300)
        .onAppear {
            manager.refreshControllers()
            launchAtLogin = (SMAppService.mainApp.status == .enabled)
        }
    }

    private var controllersListContent: some View {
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

    // MARK: - Controller Row
    private func controllerRow(_ controller: ControllerDevice) -> some View {
        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(Color.primary.opacity(0.11))
                    .frame(width: 26, height: 26)

                Image(systemName: controller.brand.iconName)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.primary)
            }

            VStack(alignment: .leading, spacing: 1.5) {
                Text(controller.name)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.88)

                HStack(spacing: 4) {
                    Image(systemName: controller.batterySymbolName)
                        .font(.caption2)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(
                            controller.isLowBattery ? .red :
                            (controller.isCharging || controller.isFull ? .green : .secondary)
                        )

                    Text(statusLabel(for: controller))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 6)

            if let percent = controller.batteryPercent {
                Text("\(percent)%")
                    .font(.callout.weight(.medium).monospacedDigit())
                    .foregroundStyle(controller.isLowBattery ? .red : .secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func statusLabel(for controller: ControllerDevice) -> String {
        if controller.isCharging {
            return "Charging"
        } else if controller.isFull {
            return "Full"
        } else if let estimate = controller.estimatedRemainingTime {
            return "Connected · \(estimate)"
        } else {
            return "Connected"
        }
    }

    // MARK: - Empty State
    private var emptyStateView: some View {
        Text("No Controllers Connected")
            .font(.callout)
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
                    .font(.body)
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
                .font(.body)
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
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isHovered ? Color.primary.opacity(0.09) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
    }
}
