<p align="center">
  <img src="assets/icon_mac.png" width="160" height="160" alt="Gamepad Battery Icon" />
</p>

<h1 align="center">Gamepad Battery</h1>

<p align="center">
  A lightweight macOS menu bar battery monitor and low-battery HUD for PlayStation, Xbox, Nintendo Switch, and MFi controllers.
</p>

<p align="center">
  <a href="https://github.com/passs0/gamepad-battery/releases/latest"><img src="https://img.shields.io/github/v/release/passs0/gamepad-battery?label=Latest%20Release&color=007AFF" alt="Latest Release" /></a>
  <img src="https://img.shields.io/badge/macOS-13.0%2B%20%7C%20Apple%20Silicon-black?logo=apple" alt="macOS 13.0+" />
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-green" alt="MIT License" /></a>
</p>

<p align="center">
  <img src="assets/hud.png" width="340" alt="Gamepad Battery Low-Battery HUD" />
  <br/><br/>
  <img src="assets/popover.png" width="340" alt="Gamepad Battery Menu Bar Popover" />
</p>

---

## What it does

- **Menu bar battery status:** Sits quietly in the menu bar with an optional live percentage readout.
- **Broad controller support:** Tracks PlayStation (DualSense, DualShock 4), Xbox, Nintendo (Switch Pro, Joy-Con), and MFi controllers natively.
- **Non-activating battery HUD:** Shows a floating capsule alert, sound, and system notification for low battery (5%–35%) and full charge (100%) without stealing focus from full-screen games.
- **Battery drain estimate:** Shows remaining battery time in the popout once enough discharging data is observed.
- **System integration & updates:** Supports **Open at Login**, sleep/wake refresh, one-click **Game Controller Settings…**, and in-app **Check for Updates…**.

## How it compares

| | Gamepad Battery | macOS System Settings | Controllers Lite |
| --- | --- | --- | --- |
| **Menu bar battery icon** | Yes | No | No |
| **Full-screen low-battery HUD** | Yes | No | No |
| **DualSense / Xbox / Switch / MFi** | Yes | Yes | Yes |
| **Free and open source** | MIT | Built in | Paid / closed |

**Where Gamepad Battery falls short:**
- Battery monitoring only — no button remapping, rumble testing, or firmware tools.
- Ad-hoc signed, not notarized with a Developer ID yet.

## Install

Download **`gamepad-battery-v1.4.0.dmg`** from [Releases](https://github.com/passs0/gamepad-battery/releases/latest) and drag `Gamepad Battery.app` to `/Applications`.

If Gatekeeper blocks the first launch:
```zsh
xattr -cr "/Applications/Gamepad Battery.app"
```

Or build from source:
```zsh
git clone https://github.com/passs0/gamepad-battery.git && cd gamepad-battery
make install
```

## Credits

Built with [Google Antigravity](https://antigravity.google) — 100% AI-written code and UI, steered and tested by hand.

## License

[MIT](LICENSE)
