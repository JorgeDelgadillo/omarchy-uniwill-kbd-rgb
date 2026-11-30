# omarchy-uniwill-kbd-rgb

Native **Omarchy** status bar plugin, CLI helper, and Linux system configuration to control the single-zone RGB keyboard backlight on **Machenike L16** (and other **Uniwill / TongFang** OEM laptops) without Windows software or OpenRGB.

<p align="center">
  <img src="assets/panel.png" alt="Omarchy Keyboard RGB Bar Panel" width="360">
</p>

## Features

- **Omarchy Bar Widget (`<user>.kbd-rgb`):** Click the keyboard icon (`󰌌`) in the bar to open a native popup panel.
- **Live Omarchy Theme Sync:** Automatically syncs the keyboard color to the active Omarchy theme (`keyboard.rgb` / `accent` in `colors.toml`) whenever you switch themes. Right-click the bar icon to toggle theme sync quickly.
- **Custom Color Picker:** 10 quick preset swatches + fine-grained **R / G / B** sliders (`0–255` automatically mapped to the EC's `0–50` channel range).
- **Brightness & Hardware Rainbow:** Control backlight brightness (`0–4`) and hardware rainbow animation directly from the panel.
- **Bilingual UI:** Follows Omarchy's live language setting (`en` and `es` included).
- **Persistent Across Reboots:** Auto-loads the `uniwill-laptop` kernel driver with `force=1`, grants non-root write permissions to the `wheel` group via `udev`, and restores your last mode/color on boot via Omarchy hooks.

---

## Why OpenRGB Doesn't Detect It (Hardware Analysis)

On laptops like the **Machenike L16** (BIOS `N.1.16MAC10`, Uniwill/TongFang chassis with ACPI device `INOU0000:00` and WMI GUIDs `ABBC0F6A`–`ABBC0F72`):

1. There is **no USB-HID / ITE keyboard controller** on USB (`lsusb`). The keyboard backlight is driven directly by the **Embedded Controller (EC)** through ACPI/WMI.
2. Modern Linux kernels ship the mainline **`uniwill-laptop`** platform driver with `led-class-multicolor` support (EC registers `0x0769`–`0x076b` for RGB, `0x0767` for static mode, `0x078c` for brightness).
3. However, the upstream DMI whitelist includes `MACHENIKE L16P` (`L16 Pro`) but not `MACHENIKE L16`, so the module does not auto-load unless `force=1` is passed.
4. Once loaded, the kernel exposes `/sys/class/leds/uniwill:multicolor:kbd_backlight` with:
   - `multi_max_intensity`: **`50 50 50`** (not `255 255 255` — writing values > 50 is rejected with `EINVAL`)
   - `max_brightness`: **`4`**
   - `/sys/devices/platform/INOU0000:00/rainbow_animation`: `0` or `1`

---

## Requirements

- Linux kernel with the `uniwill-laptop` module (`modinfo uniwill-laptop`)
- Uniwill / TongFang OEM laptop exposing `INOU0000:00` (tested on **Machenike L16**, Linux `7.2.15-4-omarchy`)
- [Omarchy](https://omarchy.org/) desktop environment (for the bar plugin and hooks; the CLI `bin/kbd-rgb` also works standalone on any Linux distro)
- Python 3 (stdlib only)
- User in the `wheel` group (default on Arch / Omarchy)

---

## Installation

```bash
git clone https://github.com/JorgeDelgadillo/omarchy-uniwill-kbd-rgb.git
cd omarchy-uniwill-kbd-rgb
./install.sh --system
```

Or install in two steps (user files first, then system driver + udev rules):

```bash
./install.sh
sudo ~/.local/bin/kbd-rgb-install-system
```

### What `install.sh` and `kbd-rgb-install-system` set up

| Path | Purpose |
|------|---------|
| `~/.local/bin/kbd-rgb` | CLI controller + JSON state manager (`~/.config/omarchy/kbd-rgb.json`) |
| `~/.local/bin/kbd-rgb-install-system` | One-time root setup script for driver & udev |
| `~/.config/omarchy/plugins/<user>.kbd-rgb/` | Native Omarchy Quickshell bar widget |
| `~/.config/omarchy/hooks/theme-set.d/50-kbd-rgb` | Re-syncs keyboard color on `omarchy theme set` |
| `~/.config/omarchy/hooks/post-boot.d/50-kbd-rgb` | Restores saved color/mode on boot |
| `/etc/modules-load.d/uniwill-laptop.conf` | Auto-loads `uniwill-laptop` at boot |
| `/etc/modprobe.d/uniwill-laptop.conf` | Passes `options uniwill-laptop force=1` |
| `/etc/udev/rules.d/90-uniwill-kbd-backlight.rules` | Grants `wheel` group write access (`0664`) to sysfs LED controls |

---

## CLI Usage

```bash
kbd-rgb status                # Print current state & hardware status as JSON
kbd-rgb sync-theme            # Switch to theme-sync mode and apply current theme color
kbd-rgb set-color "#ff2a2a"   # Switch to custom mode and set hex RGB color
kbd-rgb set-brightness 4      # Set brightness (0..4)
kbd-rgb set-rainbow 1         # Enable hardware rainbow animation (0 to disable)
kbd-rgb apply                 # Re-apply saved state (used by boot/theme hooks)
```

---

## Uninstall

```bash
./uninstall.sh
```

To also remove the system driver/udev configuration:

```bash
sudo rm -f /etc/modules-load.d/uniwill-laptop.conf \
           /etc/modprobe.d/uniwill-laptop.conf \
           /etc/udev/rules.d/90-uniwill-kbd-backlight.rules
```

---

## License

MIT — see [LICENSE](LICENSE).
