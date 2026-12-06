# Think-stick — ThinkPad TrackPoint & Touchpad Manager

- **Status:** Approved (Wayland-First, Latest GTK4/Libadwaita)
- **Owner:** Antonio De Gaetano (`@Antux912012`)
- **App ID:** `io.github.Antux912012.ThinkStick`
- **Target Path:** `/run/media/antonio/DevDisk/Projects/Think-stick`
- **Affected Components:**
  - `meson.build`, `src/meson.build`, `data/meson.build`, `tests/meson.build`
  - `src/Application.vala`, `src/Window.vala`
  - `src/Widgets/StickVisualizer.vala`
  - `src/Services/InputManager.vala`, `src/Services/Settings.vala`
  - `src/Services/StatusNotifierService.vala`, `src/Services/AutostartService.vala`
  - `scripts/thinkstick-inhibit-helper`, `data/polkit/io.github.Antux912012.ThinkStick.policy`
  - `data/io.github.Antux912012.ThinkStick.gschema.xml`, `data/io.github.Antux912012.ThinkStick.desktop.in`, `data/io.github.Antux912012.ThinkStick.metainfo.xml.in`
  - `data/icons/io.github.Antux912012.ThinkStick.svg`, `data/icons/io.github.Antux912012.ThinkStick-symbolic.svg`
  - `io.github.Antux912012.ThinkStick.yml` (Flatpak), `snap/snapcraft.yaml`, `debian/`, `packaging/think-stick.spec`, `packaging/PKGBUILD`

## 1. Problem Statement & User Goal

GNOME Settings exposes only basic pointer speed for ThinkPad TrackPoint (`org.gnome.desktop.peripherals.pointingstick`) and provides no UI toggle to disable the TrackPoint (the schema lacks `send-events`), no visual feedback of sensitivity/acceleration curves, and no GNOME panel status indicator.

**Think-stick** is a native Vala + GTK4 (`>= 4.18`) + Libadwaita (`>= 1.8`) desktop utility that provides:
1. Automatic sysfs discovery of TrackPoint (`INPUT_PROP_POINTING_STICK` bit `0x20` in `/sys/class/input/input*/properties`) and Touchpad (`ID_INPUT_TOUCHPAD`).
2. Hardware TrackPoint enable/disable via `/sys/class/input/inputN/inhibited` (`0`/`1`) through a Polkit-authorized helper (`pkexec /usr/libexec/thinkstick-inhibit-helper`), persisted across restarts.
3. Live TrackPoint tuning (`speed`, `accel-profile`, `scroll-method`) and Touchpad tuning (`send-events`, `speed`, `tap-to-click`, `disable-while-typing`) via `GLib.Settings`.
4. Interactive **animated TrackPoint visualizer** (`Gtk.DrawingArea` + `Adw.SpringAnimation`) with live deflection, spring-back physics, and sensitivity curve preview.
5. Pure Vala `GDBus` **GNOME panel indicator** (`org.kde.StatusNotifierItem` + `com.canonical.dbusmenu`, zero GTK3 dependency) with safe `Bus.watch_name` fallback + **Autostart** & background mode.

## 2. Non-Goals & Scope Boundaries

- **No X11-only `xinput` dependencies:** Works natively on GNOME Wayland and X11.
- **No GTK3 `libayatana-appindicator3`:** Panel indicator is pure `GDBus` (`<120 MB` idle RAM).
- **No silent sandbox escapes:** Flatpak/Snap builds do not bundle `flatpak-spawn --host`; hardware sysfs inhibit is scoped to native packages (`.deb`/`.rpm`/AUR) with an explicit advisory banner when running inside a strict sandbox without host helper access.

## 3. Architecture & UI Hierarchy

### Widget Hierarchy (`Window.vala`)
- `Adw.ApplicationWindow` -> `Adw.ToastOverlay` -> `Adw.ToolbarView`
  - Top bar: `Adw.HeaderBar` with `Adw.ViewSwitcher` (`Stick` | `Touchpad` | `Background`) + Primary Menu (`Preferences`, `Shortcuts` via `Adw.ShortcutsDialog`, `About` via `Adw.AboutDialog`).
  - Content: `Adw.ViewStack`:
    1. **Stick Page:** `Adw.Clamp` -> `Gtk.Box(VERTICAL)`:
       - `Adw.Banner` (when no TrackPoint found, or when sandboxed without host helper).
       - `StickVisualizer` (`Gtk.DrawingArea`, `220px` height, interactive `Gtk.GestureDrag` + `Adw.SpringAnimation` spring-back, `Gtk.Accessible` role `SLIDER`/status label, respects `Gtk.Settings.gtk_enable_animations`).
       - `Adw.PreferencesGroup("TrackPoint")`:
         - `Adw.SwitchRow` ("Enable TrackPoint") -> `InputManager.set_trackpoint_enabled (bool)`
         - `Adw.ComboRow` ("Sensitivity Preset": `Precision`, `Balanced`, `Fast`, `Custom`)
         - `Adw.ActionRow` + `Gtk.Scale` (`-1.0` to `1.0`, step `0.05`, `"Speed"`) -> `pointingstick.speed`
         - `Adw.ComboRow` ("Acceleration Profile": `Default`, `Flat`, `Adaptive`) -> `pointingstick.accel-profile`
         - `Adw.ComboRow` ("Middle-Button Scroll": `Default`, `None`, `On Button Down`) -> `pointingstick.scroll-method`
    2. **Touchpad Page:** `Adw.PreferencesPage` -> `Adw.PreferencesGroup("Touchpad")`:
       - `Adw.ComboRow` ("Touchpad Mode": `Enabled`, `Disabled`, `Disabled on External Mouse`) -> `touchpad.send-events`
       - `Adw.ActionRow` + `Gtk.Scale` (`-1.0` to `1.0`, step `0.05`) -> `touchpad.speed`
       - `Adw.SwitchRow` ("Tap to Click") -> `touchpad.tap-to-click`
       - `Adw.SwitchRow` ("Disable While Typing") -> `touchpad.disable-while-typing`
    3. **Background & Panel Page:** `Adw.PreferencesPage`:
       - `Adw.SwitchRow` ("Show GNOME Panel Indicator") -> `show-panel-indicator`
       - `Adw.SwitchRow` ("Run in Background on Close") -> `run-in-background` (only hides window when `StatusNotifierWatcher` is active on session bus, preventing invisible orphan processes on stock GNOME without AppIndicators!)
       - `Adw.SwitchRow` ("Start Automatically on Login") -> `AutostartService`

### Preset Mappings
| Preset | `speed` | `accel-profile` |
| :--- | :--- | :--- |
| `precision` | `-0.25` | `'flat'` |
| `balanced` | `0.25` | `'default'` |
| `fast` | `0.65` | `'adaptive'` |
| `custom` | user value | user value (auto-selected on manual slider/profile change) |

## 4. Interface Contracts & Schemas

- **App GSettings (`io.github.Antux912012.ThinkStick`, path `/io/github/Antux912012/ThinkStick/`):**
  - `run-in-background` (`b`, default `true`)
  - `autostart-enabled` (`b`, default `false`)
  - `show-panel-indicator` (`b`, default `true`)
  - `trackpoint-enabled` (`b`, default `true`) — persisted desired state re-applied on startup when native helper is available
  - `trackpoint-preset` (`s`, default `'balanced'`)
- **Polkit Helper (`scripts/thinkstick-inhibit-helper` -> `/usr/libexec/thinkstick-inhibit-helper`):**
  - POSIX `sh` script accepting `<inputN> <0|1>`.
  - Validates `$1` matches `^input[0-9]+$`, verifies `/sys/class/input/$1/capabilities/properties` has `INPUT_PROP_POINTING_STICK` (`0x20` bit) so arbitrary devices (keyboard/power button) cannot be inhibited, and writes `0` or `1` to `/sys/class/input/$1/inhibited`.
  - Policy `data/polkit/io.github.Antux912012.ThinkStick.policy`: action `io.github.Antux912012.ThinkStick.inhibit`, `<allow_active>auth_admin_keep</allow_active>`. Handles `pkexec` exit codes `126`/`127` gracefully without crashing.
- **D-Bus `StatusNotifierItem` (`StatusNotifierService.vala`):**
  - Registers `/StatusNotifierItem` with `org.kde.StatusNotifierWatcher.RegisterStatusNotifierItem`.
  - Implements `Category` (`"Hardware"`), `Id` (`"think-stick"`), `Title` (`"Think-stick"`), `Status` (`"Active"`), `IconName`, `IconPixmap` (`a(iiay)` ARGB32 fallback for sandboxes), `Menu` (`/MenuBar`), `Activate()`, `NewIcon` signal.
  - Implements minimal `com.canonical.dbusmenu` on `/MenuBar` (`Version = 3`, `GetLayout`, `GetGroupProperties`, `Event`, `AboutToShow`, `LayoutUpdated`) with items: `1: TrackPoint Enabled` (checkmark toggle), `2: Open Think-stick`, `3: Quit`.
- **Autostart (`AutostartService.vala`):**
  - Flatpak (`/.flatpak-info`): `org.freedesktop.portal.Background.RequestBackground` (`commandline: ["think-stick", "--background"]`, `autostart: true`).
  - Snap (`$SNAP`): `$SNAP_USER_DATA/.config/autostart/io.github.Antux912012.ThinkStick.desktop`.
  - Native: `$XDG_CONFIG_HOME/autostart/io.github.Antux912012.ThinkStick.desktop`.

## 5. Packaging Matrix

- **Flatpak (`io.github.Antux912012.ThinkStick.yml`):** `org.gnome.Platform` `'50'`, `--talk-name=org.kde.StatusNotifierWatcher`, `--talk-name=org.freedesktop.portal.Background`, `--talk-name=ca.desrt.dconf`, `--filesystem=xdg-run/dconf`, `--filesystem=/sys/class/input:ro`.
- **Snap (`snap/snapcraft.yaml`):** `base: core26`, `confinement: strict`, `grade: stable`, `extensions: [gnome]`, plugs: `hardware-observe`, `gsettings`.
- **`.deb`, `.rpm`, `PKGBUILD`:** `gtk4 >= 4.18`, `libadwaita-1 >= 1.8`, `polkit` (`pkexec`), installs `/usr/libexec/thinkstick-inhibit-helper` and Polkit policy.

## 6. Verification & Acceptance Criteria

1. `meson compile` and `meson test` pass in `localhost/debian-vala-builder:latest` (unit tests for `capabilities/properties` bitmask `0x20` parsing, preset mapping, and settings fallback).
2. `appstreamcli validate` and `desktop-file-validate` pass.
3. `.deb`, `.rpm`, `.snap`, `.flatpak`, and `packaging/PKGBUILD` built and verified.
