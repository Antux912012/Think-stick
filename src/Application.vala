/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

using ThinkStick.Services;

namespace ThinkStick {

    public class Application : Adw.Application {
        private InputManager input_mgr;
        private StatusNotifierService sni_svc;
        private Window? main_win = null;
        private bool start_background = false;

        public Application () {
            Object (
                application_id: ThinkStick.Config.APP_ID,
                flags: ApplicationFlags.HANDLES_COMMAND_LINE
            );
        }

        protected override void startup () {
            base.startup ();

            var css = new Gtk.CssProvider ();
            css.load_from_resource (ThinkStick.Config.RESOURCE_PATH + "/style.css");
            var display = Gdk.Display.get_default ();
            if (display != null) {
                Gtk.StyleContext.add_provider_for_display (display, css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION);
            }

            input_mgr = new InputManager ();
            sni_svc = new StatusNotifierService ();

            var settings = ThinkStick.Services.Settings.get_default ();
            sni_svc.update_toggle_availability (input_mgr.helper_available && input_mgr.has_trackpoint ());

            sni_svc.open_window_requested.connect (() => {
                present_main_window ();
            });
            sni_svc.toggle_trackpoint_requested.connect (() => {
                bool next = !input_mgr.is_trackpoint_enabled ();
                input_mgr.set_trackpoint_enabled_async.begin (next, (obj, res) => {
                    input_mgr.set_trackpoint_enabled_async.end (res);
                    sni_svc.update_trackpoint_state (input_mgr.is_trackpoint_enabled ());
                });
            });
            sni_svc.quit_requested.connect (() => {
                quit_cleanly ();
            });

            if (settings.show_panel_indicator) {
                sni_svc.start ();
            }

            var shortcuts_act = new GLib.SimpleAction ("shortcuts", null);
            shortcuts_act.activate.connect (show_shortcuts_dialog);
            add_action (shortcuts_act);

            var about_act = new GLib.SimpleAction ("about", null);
            about_act.activate.connect (show_about_dialog);
            add_action (about_act);

            var quit_act = new GLib.SimpleAction ("quit", null);
            quit_act.activate.connect (quit_cleanly);
            add_action (quit_act);

            set_accels_for_action ("app.quit", { "<Control>q" });
        }

        protected override int command_line (ApplicationCommandLine cmd) {
            string[] args = cmd.get_arguments ();
            foreach (string arg in args) {
                if (arg == "--background") {
                    start_background = true;
                }
            }
            activate ();
            return 0;
        }

        protected override void activate () {
            if (start_background) {
                start_background = false;
                var settings = ThinkStick.Services.Settings.get_default ();
                if (settings.show_panel_indicator) {
                    hold ();
                    // Avoid staying headless forever if GNOME Shell lacks StatusNotifierWatcher.
                    Timeout.add_seconds (3, () => {
                        if (!sni_svc.watcher_available && main_win == null) {
                            release ();
                            present_main_window ();
                        }
                        return Source.REMOVE;
                    });
                    return;
                }
            }
            present_main_window ();
        }

        private void present_main_window () {
            if (main_win == null) {
                main_win = new Window (this, input_mgr, sni_svc);
            }
            main_win.present ();
        }

        private void quit_cleanly () {
            sni_svc.stop ();
            if (main_win != null) {
                main_win.prepare_quit ();
            }
            quit ();
        }

        private void show_shortcuts_dialog () {
            var dlg = new Adw.ShortcutsDialog ();
            var section = new Adw.ShortcutsSection ("General");
            section.add (new Adw.ShortcutsItem ("Quit", "<Control>q"));
            dlg.add (section);
            dlg.present (main_win);
        }

        private void show_about_dialog () {
            var about = new Adw.AboutDialog () {
                application_name = "Think-stick",
                application_icon = ThinkStick.Config.APP_ID,
                version = ThinkStick.Config.VERSION,
                developer_name = "Antonio De Gaetano",
                comments = "ThinkPad TrackPoint & Touchpad Manager for GNOME Wayland",
                copyright = "© 2026 Antonio De Gaetano",
                license_type = Gtk.License.GPL_3_0,
                website = "https://github.com/Antux912012/Think-stick",
                issue_url = "https://github.com/Antux912012/Think-stick/issues"
            };
            about.present (main_win);
        }
    }
}
