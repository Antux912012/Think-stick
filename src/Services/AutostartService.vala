/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Services {

    public class AutostartService : GLib.Object {
        private const string DESKTOP_FILENAME = "io.github.Antux912012.ThinkStick.desktop";

        public static bool is_flatpak () {
            return GLib.FileUtils.test ("/.flatpak-info", GLib.FileTest.EXISTS);
        }

        public static bool is_snap () {
            return GLib.Environment.get_variable ("SNAP") != null;
        }

        private static string get_autostart_dir () {
            if (is_snap ()) {
                string? snap_user = GLib.Environment.get_variable ("SNAP_USER_DATA");
                if (snap_user != null && snap_user.length > 0) {
                    return Path.build_filename (snap_user, ".config", "autostart");
                }
            }
            return Path.build_filename (GLib.Environment.get_user_config_dir (), "autostart");
        }

        public static bool is_autostart_enabled () {
            if (is_flatpak ()) {
                return Settings.get_default ().autostart_enabled;
            }
            string path = Path.build_filename (get_autostart_dir (), DESKTOP_FILENAME);
            return GLib.FileUtils.test (path, GLib.FileTest.EXISTS);
        }

        public static async bool set_autostart_enabled_async (bool enabled) {
            if (is_flatpak ()) {
                bool ok = yield request_background_portal_async (enabled);
                if (ok) {
                    Settings.get_default ().autostart_enabled = enabled;
                }
                return ok;
            }

            string dir = get_autostart_dir ();
            string path = Path.build_filename (dir, DESKTOP_FILENAME);
            if (!enabled) {
                GLib.FileUtils.remove (path);
                Settings.get_default ().autostart_enabled = false;
                return true;
            }

            try {
                DirUtils.create_with_parents (dir, 0755);
                string exec_cmd = is_snap () ? "think-stick --background" : "think-stick --background";
                string content = "[Desktop Entry]\n"
                    + "Type=Application\n"
                    + "Name=Think-stick\n"
                    + "Comment=ThinkPad TrackPoint & Touchpad Manager\n"
                    + "Exec=" + exec_cmd + "\n"
                    + "Icon=io.github.Antux912012.ThinkStick\n"
                    + "X-GNOME-Autostart-enabled=true\n"
                    + "NoDisplay=false\n";
                GLib.FileUtils.set_contents (path, content);
                Settings.get_default ().autostart_enabled = true;
                return true;
            } catch (GLib.Error e) {
                warning ("Failed to write autostart entry: %s", e.message);
                return false;
            }
        }

        private static async bool request_background_portal_async (bool autostart) {
            try {
                var conn = yield GLib.Bus.get (GLib.BusType.SESSION);
                var opts = new GLib.VariantBuilder (new GLib.VariantType ("a{sv}"));
                opts.add ("{sv}", "reason", new GLib.Variant.string ("Keep Think-stick panel indicator active"));
                opts.add ("{sv}", "autostart", new GLib.Variant.boolean (autostart));
                opts.add ("{sv}", "commandline", new GLib.Variant.strv ({ "think-stick", "--background" }));

                yield conn.call (
                    "org.freedesktop.portal.Desktop",
                    "/org/freedesktop/portal/desktop",
                    "org.freedesktop.portal.Background",
                    "RequestBackground",
                    new GLib.Variant ("(sa{sv})", "", opts),
                    null,
                    GLib.DBusCallFlags.NONE,
                    -1,
                    null
                );
                return true;
            } catch (GLib.Error e) {
                warning ("Background portal request failed: %s", e.message);
                return false;
            }
        }
    }
}
