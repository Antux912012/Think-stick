/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Services {

    public class Settings : GLib.Object {
        private static Settings? _instance = null;
        private GLib.Settings? schema = null;
        private GLib.SettingsSchema? resolved = null;

        private bool _run_in_background = true;
        private bool _autostart_enabled = false;
        private bool _show_panel_indicator = true;
        private bool _trackpoint_enabled = true;
        private string _trackpoint_preset = "balanced";

        public signal void changed ();

        public static Settings get_default () {
            if (_instance == null) {
                _instance = new Settings ();
            }
            return _instance;
        }

        private Settings () {
            var src = GLib.SettingsSchemaSource.get_default ();
            if (src != null) {
                resolved = src.lookup (ThinkStick.Config.APP_ID, true);
            }
            if (resolved != null) {
                schema = new GLib.Settings (ThinkStick.Config.APP_ID);
            }
        }

        private bool has_key (string key) {
            return schema != null && resolved != null && resolved.has_key (key);
        }

        public bool run_in_background {
            get { return has_key ("run-in-background") ? schema.get_boolean ("run-in-background") : _run_in_background; }
            set {
                if (has_key ("run-in-background")) schema.set_boolean ("run-in-background", value);
                _run_in_background = value;
                changed ();
            }
        }

        public bool autostart_enabled {
            get { return has_key ("autostart-enabled") ? schema.get_boolean ("autostart-enabled") : _autostart_enabled; }
            set {
                if (has_key ("autostart-enabled")) schema.set_boolean ("autostart-enabled", value);
                _autostart_enabled = value;
                changed ();
            }
        }

        public bool show_panel_indicator {
            get { return has_key ("show-panel-indicator") ? schema.get_boolean ("show-panel-indicator") : _show_panel_indicator; }
            set {
                if (has_key ("show-panel-indicator")) schema.set_boolean ("show-panel-indicator", value);
                _show_panel_indicator = value;
                changed ();
            }
        }

        public bool trackpoint_enabled {
            get { return has_key ("trackpoint-enabled") ? schema.get_boolean ("trackpoint-enabled") : _trackpoint_enabled; }
            set {
                if (has_key ("trackpoint-enabled")) schema.set_boolean ("trackpoint-enabled", value);
                _trackpoint_enabled = value;
                changed ();
            }
        }

        public string trackpoint_preset {
            owned get { return has_key ("trackpoint-preset") ? schema.get_string ("trackpoint-preset") : _trackpoint_preset; }
            set {
                if (has_key ("trackpoint-preset")) schema.set_string ("trackpoint-preset", value);
                _trackpoint_preset = value;
                changed ();
            }
        }
    }
}
