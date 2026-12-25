# Think-stick

Think-stick is a native GTK4 and Libadwaita utility for ThinkPad users on GNOME Wayland.

## Supported Packaging Formats
- **Native (recommended):** `.deb` (Debian/Ubuntu), `.rpm` (Fedora), **AUR** (`packaging/PKGBUILD`), and **NixOS** (`flake.nix`) — full hardware TrackPoint enable/disable via Polkit-authorized sysfs inhibition and live GNOME Wayland `dconf`/GSettings tuning.
- **Snap (`core26`, strict):** `snap/snapcraft.yaml` — includes `gsettings` and `hardware-observe` plugs. Connect hardware inspection after install with:
  ```bash
  sudo snap connect think-stick:hardware-observe
  ```
- **Flatpak (deprecated):** Removed because `org.gnome.Platform` 50/51 omits `libdconfsettings.so` (preventing live host `org.gnome.desktop.peripherals.*` GSettings updates) and host `polkitd` cannot authorize privileged sysfs input inhibition from inside Flatpak.

## Features
- **Interactive TrackPoint Visualizer:** Animated G/H/B TrackPoint dome with spring-back physics (`Adw.SpringAnimation`) and live response curve preview.
- **TrackPoint Tuning:** Sensitivity presets (`Precision`, `Balanced`, `Fast`, `Custom`), pointer speed, acceleration profile (`default`, `flat`, `adaptive`), and middle-button scroll method via `org.gnome.desktop.peripherals.pointingstick`.
- **Hardware TrackPoint Toggle:** Enable or disable TrackPoint input via `/sys/class/input/inputN/inhibited` and a Polkit-authorized helper on native packages (`.deb`, `.rpm`, AUR, NixOS).
- **Touchpad Controls:** Mode, speed, tap-to-click, and disable-while-typing.
- **GNOME Panel Indicator & Autostart:** Pure `GDBus` `StatusNotifierItem` indicator with quick toggle, background mode, and login autostart.

## Build & Test
```bash
meson setup build
meson compile -C build
meson test -C build --print-errorlogs
```

---

<p align="center">
  <a href="https://lounge.ai/@antux912012"><img src="https://lounge.ai/api/badge/antux912012" alt="Antonio De Gaetano on AI Lounge" height="28"></a>
</p>
