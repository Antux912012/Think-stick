/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Services {

    public class AutostartService : GLib.Object {
        private const string DESKTOP_FILENAME = "io.github.Antux912012.ThinkStick.desktop";
        private static int token_counter = 0;

        public static bool is_flatpak () {
            return GLib.FileUtils.test ("/.flatpak-info", GLib.FileTest.EXISTS);
        }

        public static bool is_snap () {
            return GLib.Environment.get_variable ("SNAP") != null;
        }

        public static bool is_sandboxed () {
            return is_flatpak () || is_snap ();
        }

        private static string get_autostart_dir () {
            return Path.build_filename (GLib.Environment.get_user_config_dir (), "autostart");
        }

        public static bool is_autostart_enabled () {
            if (is_sandboxed ()) {
                return Settings.get_default ().autostart_enabled;
            }
            string path = Path.build_filename (get_autostart_dir (), DESKTOP_FILENAME);
            return GLib.FileUtils.test (path, GLib.FileTest.EXISTS);
        }

        public static async bool set_autostart_enabled_async (bool enabled) {
            if (is_sandboxed ()) {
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
                string content = "[Desktop Entry]\n"
                    + "Type=Application\n"
                    + "Name=Think-stick\n"
                    + "Comment=ThinkPad TrackPoint & Touchpad Manager\n"
                    + "Exec=think-stick --background\n"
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
                string? unique = conn.get_unique_name ();
                if (unique == null || unique.length == 0) {
                    return false;
                }
                string sender = unique.replace (".", "_").replace (":", "");
                token_counter++;
                string token = "thinkstick_%u_%d".printf ((uint) GLib.get_monotonic_time (), token_counter);
                string request_path = "/org/freedesktop/portal/desktop/request/%s/%s".printf (sender, token);

                bool response_received = false;
                bool approved = false;
                uint sub_id = conn.signal_subscribe (
                    "org.freedesktop.portal.Desktop",
                    "org.freedesktop.portal.Request",
                    "Response",
                    request_path,
                    null,
                    GLib.DBusSignalFlags.NO_MATCH_RULE,
                    (connection, sender_name, object_path, interface_name, signal_name, parameters) => {
                        uint32 code = 2;
                        Variant? results = null;
                        parameters.get ("(u@a{sv})", out code, out results);
                        if (code == 0) {
                            bool res_autostart = autostart;
                            if (results != null) {
                                Variant? v = results.lookup_value ("autostart", VariantType.BOOLEAN);
                                if (v != null) res_autostart = v.get_boolean ();
                            }
                            approved = (res_autostart == autostart);
                        }
                        response_received = true;
                        request_background_portal_async.callback ();
                    }
                );

                var opts = new GLib.VariantBuilder (new GLib.VariantType ("a{sv}"));
                opts.add ("{sv}", "handle_token", new GLib.Variant.string (token));
                opts.add ("{sv}", "reason", new GLib.Variant.string ("Keep Think-stick panel indicator active"));
                opts.add ("{sv}", "autostart", new GLib.Variant.boolean (autostart));
                opts.add ("{sv}", "commandline", new GLib.Variant.strv ({ "think-stick", "--background" }));

                try {
                    yield conn.call (
                        "org.freedesktop.portal.Desktop",
                        "/org/freedesktop/portal/desktop",
                        "org.freedesktop.portal.Background",
                        "RequestBackground",
                        new GLib.Variant ("(sa{sv})", "", opts.end ()),
                        new GLib.VariantType ("(o)"),
                        GLib.DBusCallFlags.NONE,
                        -1,
                        null
                    );
                } catch (GLib.Error call_err) {
                    conn.signal_unsubscribe (sub_id);
                    warning ("Background portal request failed: %s", call_err.message);
                    return false;
                }

                // Timeout safeguard if the portal never emits Response.
                uint timeout_id = Timeout.add_seconds (30, () => {
                    if (!response_received) {
                        response_received = true;
                        request_background_portal_async.callback ();
                    }
                    return Source.REMOVE;
                });

                if (!response_received) {
                    yield;
                }
                if (timeout_id != 0 && !response_received) {
                    Source.remove (timeout_id);
                }
                conn.signal_unsubscribe (sub_id);
                return approved;
            } catch (GLib.Error e) {
                warning ("Background portal error: %s", e.message);
                return false;
            }
        }
    }
}
