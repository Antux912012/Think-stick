/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Services {

    public struct PresetValues {
        public double speed;
        public string accel_profile;
    }

    public class InputDeviceInfo : GLib.Object {
        public string sys_name { get; construct; }
        public string name { get; construct; }
        public bool is_pointing_stick { get; construct; }
        public bool is_touchpad { get; construct; }
        public bool inhibited { get; set; }

        public InputDeviceInfo (string sys_name, string name, bool is_pointing_stick, bool is_touchpad, bool inhibited) {
            Object (
                sys_name: sys_name,
                name: name,
                is_pointing_stick: is_pointing_stick,
                is_touchpad: is_touchpad,
                inhibited: inhibited
            );
        }
    }

    public class InputManager : GLib.Object {
        private GLib.Settings? stick_settings = null;
        private GLib.Settings? touchpad_settings = null;

        public InputDeviceInfo? trackpoint_device { get; private set; default = null; }
        public InputDeviceInfo? touchpad_device { get; private set; default = null; }
        public bool sandboxed { get; private set; default = false; }
        public bool is_flatpak { get; private set; default = false; }
        public bool is_snap { get; private set; default = false; }
        public bool helper_available { get; private set; default = false; }
        public bool sysfs_access_denied { get; private set; default = false; }
        public bool stick_settings_available { get; private set; default = false; }
        public bool touchpad_settings_available { get; private set; default = false; }
        public bool gsettings_isolated { get; private set; default = false; }

        public signal void state_changed ();

        public InputManager () {
            is_flatpak = GLib.FileUtils.test ("/.flatpak-info", GLib.FileTest.EXISTS);
            is_snap = GLib.Environment.get_variable ("SNAP") != null;
            sandboxed = is_flatpak || is_snap;

            string helper_path = Path.build_filename (ThinkStick.Config.LIBEXECDIR, "thinkstick-inhibit-helper");
            helper_available = !sandboxed
                && GLib.FileUtils.test (helper_path, GLib.FileTest.IS_EXECUTABLE)
                && GLib.Environment.find_program_in_path ("pkexec") != null;

            string? backend_env = GLib.Environment.get_variable ("GSETTINGS_BACKEND");
            if (is_flatpak && (backend_env == null || backend_env == "keyfile" || backend_env == "memory")) {
                // org.gnome.Platform 50/51 does not bundle libdconfsettings.so, so
                // GLib.Settings silently writes to a private per-app keyfile.
                gsettings_isolated = true;
            }

            var src = GLib.SettingsSchemaSource.get_default ();
            if (src != null) {
                if (src.lookup ("org.gnome.desktop.peripherals.pointingstick", true) != null) {
                    stick_settings = new GLib.Settings ("org.gnome.desktop.peripherals.pointingstick");
                    stick_settings_available = true;
                    stick_settings.changed.connect ((key) => {
                        state_changed ();
                    });
                }
                if (src.lookup ("org.gnome.desktop.peripherals.touchpad", true) != null) {
                    touchpad_settings = new GLib.Settings ("org.gnome.desktop.peripherals.touchpad");
                    touchpad_settings_available = true;
                    touchpad_settings.changed.connect ((key) => {
                        state_changed ();
                    });
                }
            }

            refresh_devices ();
        }

        public static bool is_pointing_stick_properties (string properties_hex) {
            string trimmed = properties_hex.strip ();
            if (trimmed.length == 0) return false;
            string[] tokens = trimmed.split_set (" \t\n");
            string last = tokens[tokens.length - 1];
            uint64 val = 0;
            if (uint64.try_parse ("0x" + last, out val, null, 16)) {
                return (val & 0x20) != 0;
            }
            return false;
        }

        public static PresetValues get_preset_values (string preset_id) {
            switch (preset_id) {
                case "precision":
                    return { -0.25, "flat" };
                case "fast":
                    return { 0.65, "adaptive" };
                case "balanced":
                default:
                    return { 0.25, "default" };
            }
        }

        public void refresh_devices () {
            trackpoint_device = null;
            touchpad_device = null;
            sysfs_access_denied = false;

            string base_dir = "/sys/class/input";
            try {
                var dir = Dir.open (base_dir);
                string? entry = null;
                while ((entry = dir.read_name ()) != null) {
                    if (!entry.has_prefix ("input")) continue;
                    string dev_path = Path.build_filename (base_dir, entry);
                    string name_path = Path.build_filename (dev_path, "name");
                    string props_path = Path.build_filename (dev_path, "capabilities", "properties");
                    if (!GLib.FileUtils.test (name_path, GLib.FileTest.EXISTS)) continue;

                    try {
                        string dev_name = "";
                        if (!GLib.FileUtils.get_contents (name_path, out dev_name)) {
                            continue;
                        }
                        dev_name = dev_name.strip ();

                        string props = "";
                        if (GLib.FileUtils.test (props_path, GLib.FileTest.EXISTS)) {
                            GLib.FileUtils.get_contents (props_path, out props);
                        }

                        bool is_stick = is_pointing_stick_properties (props);
                        bool inhibited = false;
                        string inh_path = Path.build_filename (dev_path, "inhibited");
                        if (GLib.FileUtils.test (inh_path, GLib.FileTest.EXISTS)) {
                            string inh_raw = "0";
                            if (GLib.FileUtils.get_contents (inh_path, out inh_raw)) {
                                inhibited = (inh_raw.strip () == "1");
                            }
                        }

                        if (is_stick && trackpoint_device == null) {
                            trackpoint_device = new InputDeviceInfo (entry, dev_name, true, false, inhibited);
                        } else if (!is_stick && dev_name.down ().contains ("touchpad") && touchpad_device == null) {
                            touchpad_device = new InputDeviceInfo (entry, dev_name, false, true, inhibited);
                        }
                    } catch (GLib.FileError fe) {
                        if (fe is GLib.FileError.ACCES || fe is GLib.FileError.PERM) {
                            sysfs_access_denied = true;
                        }
                        // Skip unreadable input entry and continue scanning others.
                    }
                }
            } catch (GLib.FileError e) {
                if (e is GLib.FileError.ACCES || e is GLib.FileError.PERM) {
                    sysfs_access_denied = true;
                }
            }
        }

        public bool has_trackpoint () {
            return trackpoint_device != null;
        }

        public bool is_trackpoint_enabled () {
            if (trackpoint_device != null) {
                return !trackpoint_device.inhibited;
            }
            return Settings.get_default ().trackpoint_enabled;
        }

        public async bool set_trackpoint_enabled_async (bool enabled) {
            if (trackpoint_device == null || !helper_available) {
                return false;
            }
            string helper_path = Path.build_filename (ThinkStick.Config.LIBEXECDIR, "thinkstick-inhibit-helper");
            string val = enabled ? "0" : "1";
            try {
                var proc = new GLib.Subprocess.newv (
                    { "pkexec", helper_path, trackpoint_device.sys_name, val },
                    GLib.SubprocessFlags.NONE
                );
                yield proc.wait_check_async (null);
                refresh_devices ();
                Settings.get_default ().trackpoint_enabled = is_trackpoint_enabled ();
                state_changed ();
                return true;
            } catch (GLib.Error e) {
                refresh_devices ();
                state_changed ();
                return false;
            }
        }

        public double get_stick_speed () {
            return (stick_settings != null) ? stick_settings.get_double ("speed") : 0.0;
        }

        public void set_stick_speed (double speed) {
            double clamped = speed.clamp (-1.0, 1.0);
            if (stick_settings != null) stick_settings.set_double ("speed", clamped);
            state_changed ();
        }

        public string get_stick_accel_profile () {
            return (stick_settings != null) ? stick_settings.get_string ("accel-profile") : "default";
        }

        public void set_stick_accel_profile (string profile) {
            if (stick_settings != null) stick_settings.set_string ("accel-profile", profile);
            state_changed ();
        }

        public string get_stick_scroll_method () {
            return (stick_settings != null) ? stick_settings.get_string ("scroll-method") : "default";
        }

        public void set_stick_scroll_method (string method) {
            if (stick_settings != null) stick_settings.set_string ("scroll-method", method);
            state_changed ();
        }

        public void apply_preset (string preset_id) {
            if (preset_id == "custom") {
                Settings.get_default ().trackpoint_preset = "custom";
                return;
            }
            var vals = get_preset_values (preset_id);
            set_stick_speed (vals.speed);
            set_stick_accel_profile (vals.accel_profile);
            Settings.get_default ().trackpoint_preset = preset_id;
        }

        public string get_touchpad_send_events () {
            return (touchpad_settings != null) ? touchpad_settings.get_string ("send-events") : "enabled";
        }

        public void set_touchpad_send_events (string mode) {
            if (touchpad_settings != null) touchpad_settings.set_string ("send-events", mode);
            state_changed ();
        }

        public double get_touchpad_speed () {
            return (touchpad_settings != null) ? touchpad_settings.get_double ("speed") : 0.0;
        }

        public void set_touchpad_speed (double speed) {
            if (touchpad_settings != null) touchpad_settings.set_double ("speed", speed.clamp (-1.0, 1.0));
            state_changed ();
        }

        public bool get_touchpad_tap_to_click () {
            return (touchpad_settings != null) ? touchpad_settings.get_boolean ("tap-to-click") : true;
        }

        public void set_touchpad_tap_to_click (bool enabled) {
            if (touchpad_settings != null) touchpad_settings.set_boolean ("tap-to-click", enabled);
            state_changed ();
        }

        public bool get_touchpad_dwt () {
            return (touchpad_settings != null) ? touchpad_settings.get_boolean ("disable-while-typing") : true;
        }

        public void set_touchpad_dwt (bool enabled) {
            if (touchpad_settings != null) touchpad_settings.set_boolean ("disable-while-typing", enabled);
            state_changed ();
        }
    }
}
