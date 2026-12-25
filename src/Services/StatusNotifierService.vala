/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Services {

    public struct SniPixmap {
        public int width;
        public int height;
        public uint8[] data;
    }

    public struct DbusMenuItem {
        public int id;
        public HashTable<string, Variant> props;
        public Variant[] children;
    }

    [DBus (name = "org.kde.StatusNotifierItem")]
    public class SniItemObject : GLib.Object {
        public string Category { get; set; default = "Hardware"; }
        public string Id { get; set; default = "think-stick"; }
        public string Title { get; set; default = "Think-stick"; }
        public string Status { get; set; default = "Active"; }
        public string IconName { get; set; default = "io.github.Antux912012.ThinkStick-enabled-symbolic"; }
        public SniPixmap[] IconPixmap { owned get; set; }
        public bool ItemIsMenu { get; set; default = false; }
        public ObjectPath Menu { get; set; default = new ObjectPath ("/MenuBar"); }

        public signal void NewIcon ();
        public signal void NewStatus (string status);
        public signal void activated_requested ();

        public SniItemObject () {
            IconPixmap = build_dot_pixmap (true);
        }

        public void Activate (int x, int y) throws GLib.Error {
            activated_requested ();
        }

        public void SecondaryActivate (int x, int y) throws GLib.Error {
            activated_requested ();
        }

        public void ContextMenu (int x, int y) throws GLib.Error {
        }

        public void Scroll (int delta, string orientation) throws GLib.Error {
        }

        public void update_enabled (bool enabled) {
            IconName = enabled
                ? "io.github.Antux912012.ThinkStick-enabled-symbolic"
                : "io.github.Antux912012.ThinkStick-disabled-symbolic";
            IconPixmap = build_dot_pixmap (enabled);
            NewIcon ();
        }

        private static SniPixmap[] build_dot_pixmap (bool enabled) {
            int sz = 22;
            uint8[] buf = new uint8[sz * sz * 4];
            double cx = (sz - 1) / 2.0;
            double cy = (sz - 1) / 2.0;
            for (int y = 0; y < sz; y++) {
                for (int x = 0; x < sz; x++) {
                    double dx = x - cx;
                    double dy = y - cy;
                    double dist = Math.sqrt (dx * dx + dy * dy);
                    int idx = (y * sz + x) * 4;
                    if (dist <= 6.5) {
                        // ARGB32 network-order: A, R, G, B
                        buf[idx + 0] = 255;
                        buf[idx + 1] = enabled ? (uint8) 224 : (uint8) 128;
                        buf[idx + 2] = enabled ? (uint8) 27 : (uint8) 128;
                        buf[idx + 3] = enabled ? (uint8) 36 : (uint8) 128;
                    } else if (dist >= 8.0 && dist <= 9.6) {
                        buf[idx + 0] = 220;
                        buf[idx + 1] = 236;
                        buf[idx + 2] = 239;
                        buf[idx + 3] = 244;
                    }
                }
            }
            return { SniPixmap () { width = sz, height = sz, data = buf } };
        }
    }

    [DBus (name = "com.canonical.dbusmenu")]
    public class DbusMenuObject : GLib.Object {
        public uint Version { get; set; default = 3; }
        public uint revision = 1;
        public bool trackpoint_enabled = true;
        public bool toggle_available = false;

        public signal void LayoutUpdated (uint revision, int parent);
        public signal void toggle_trackpoint_requested ();
        public signal void open_window_requested ();
        public signal void quit_requested ();

        public void GetLayout (
            int parent_id,
            int recursion_depth,
            string[] property_names,
            out uint out_revision,
            out DbusMenuItem layout
        ) throws GLib.Error {
            out_revision = revision;

            var item_toggle = new HashTable<string, Variant> (str_hash, str_equal);
            item_toggle.insert ("label", new Variant.string ("TrackPoint Enabled"));
            item_toggle.insert ("toggle-type", new Variant.string ("checkmark"));
            item_toggle.insert ("toggle-state", new Variant.int32 (trackpoint_enabled ? 1 : 0));
            item_toggle.insert ("visible", new Variant.boolean (true));
            item_toggle.insert ("enabled", new Variant.boolean (toggle_available));

            var item_open = new HashTable<string, Variant> (str_hash, str_equal);
            item_open.insert ("label", new Variant.string ("Open Think-stick"));
            item_open.insert ("visible", new Variant.boolean (true));
            item_open.insert ("enabled", new Variant.boolean (true));

            var item_quit = new HashTable<string, Variant> (str_hash, str_equal);
            item_quit.insert ("label", new Variant.string ("Quit"));
            item_quit.insert ("visible", new Variant.boolean (true));
            item_quit.insert ("enabled", new Variant.boolean (true));

            var root_props = new HashTable<string, Variant> (str_hash, str_equal);
            root_props.insert ("children-display", new Variant.string ("submenu"));

            Variant v1 = build_menu_item_variant (1, item_toggle);
            Variant v2 = build_menu_item_variant (2, item_open);
            Variant v3 = build_menu_item_variant (3, item_quit);

            layout = { 0, root_props, { v1, v2, v3 } };
        }

        private static Variant build_menu_item_variant (int id, HashTable<string, Variant> props) {
            var b = new VariantBuilder (new VariantType ("(ia{sv}av)"));
            b.add ("i", id);
            b.open (new VariantType ("a{sv}"));
            props.foreach ((k, v) => {
                b.add ("{sv}", k, v);
            });
            b.close ();
            b.open (new VariantType ("av"));
            b.close ();
            return b.end ();
        }

        public bool AboutToShow (int id) throws GLib.Error {
            return false;
        }

        public void Event (int id, string event_id, Variant data, uint timestamp) throws GLib.Error {
            if (event_id != "clicked") return;
            if (id == 1) toggle_trackpoint_requested ();
            else if (id == 2) open_window_requested ();
            else if (id == 3) quit_requested ();
        }

        public void set_trackpoint_enabled (bool enabled) {
            trackpoint_enabled = enabled;
            revision++;
            LayoutUpdated (revision, 0);
        }

        public void set_toggle_available (bool available) {
            if (toggle_available == available) return;
            toggle_available = available;
            revision++;
            LayoutUpdated (revision, 0);
        }
    }

    public class StatusNotifierService : GLib.Object {
        private DBusConnection? conn = null;
        private SniItemObject? sni_item = null;
        private DbusMenuObject? menu_obj = null;
        private uint sni_reg_id = 0;
        private uint menu_reg_id = 0;
        private uint watcher_id = 0;

        public bool watcher_available { get; private set; default = false; }

        public signal void watcher_availability_changed (bool available);
        public signal void open_window_requested ();
        public signal void toggle_trackpoint_requested ();
        public signal void quit_requested ();

        public void start () {
            if (watcher_id != 0) return;

            watcher_id = GLib.Bus.watch_name (
                GLib.BusType.SESSION,
                "org.kde.StatusNotifierWatcher",
                GLib.BusNameWatcherFlags.NONE,
                (connection, name, owner) => {
                    conn = connection;
                    watcher_available = true;
                    register_item ();
                    watcher_availability_changed (true);
                },
                (connection, name) => {
                    watcher_available = false;
                    watcher_availability_changed (false);
                }
            );
        }

        private void register_item () {
            if (conn == null) return;
            try {
                if (sni_item == null) {
                    sni_item = new SniItemObject ();
                    sni_item.activated_requested.connect (() => open_window_requested ());
                    sni_reg_id = conn.register_object ("/StatusNotifierItem", sni_item);
                }
                if (menu_obj == null) {
                    menu_obj = new DbusMenuObject ();
                    menu_obj.open_window_requested.connect (() => open_window_requested ());
                    menu_obj.toggle_trackpoint_requested.connect (() => toggle_trackpoint_requested ());
                    menu_obj.quit_requested.connect (() => quit_requested ());
                    menu_reg_id = conn.register_object ("/MenuBar", menu_obj);
                }
                conn.call.begin (
                    "org.kde.StatusNotifierWatcher",
                    "/StatusNotifierWatcher",
                    "org.kde.StatusNotifierWatcher",
                    "RegisterStatusNotifierItem",
                    new GLib.Variant ("(s)", "/StatusNotifierItem"),
                    null,
                    GLib.DBusCallFlags.NONE,
                    -1,
                    null,
                    (obj, res) => {
                        try {
                            conn.call.end (res);
                        } catch (GLib.Error reg_err) {
                            warning ("RegisterStatusNotifierItem failed: %s", reg_err.message);
                        }
                    }
                );
            } catch (GLib.Error e) {
                warning ("Failed to register StatusNotifierItem: %s", e.message);
            }
        }

        public void update_trackpoint_state (bool enabled) {
            if (sni_item != null) sni_item.update_enabled (enabled);
            if (menu_obj != null) menu_obj.set_trackpoint_enabled (enabled);
        }

        public void update_toggle_availability (bool available) {
            if (menu_obj != null) menu_obj.set_toggle_available (available);
        }

        public void stop () {
            if (conn != null) {
                if (sni_reg_id != 0) {
                    conn.unregister_object (sni_reg_id);
                    sni_reg_id = 0;
                }
                if (menu_reg_id != 0) {
                    conn.unregister_object (menu_reg_id);
                    menu_reg_id = 0;
                }
            }
            if (watcher_id != 0) {
                GLib.Bus.unwatch_name (watcher_id);
                watcher_id = 0;
            }
            watcher_available = false;
        }
    }
}
