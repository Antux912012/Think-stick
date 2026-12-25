/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

using ThinkStick.Services;
using ThinkStick.Widgets;

namespace ThinkStick {

    public class Window : Adw.ApplicationWindow {
        private InputManager input_mgr;
        private StatusNotifierService sni_svc;
        private Adw.ToastOverlay toast_overlay;
        private Adw.ViewStack view_stack;
        private StickVisualizer visualizer;

        private Adw.Banner status_banner;
        private Adw.PreferencesGroup deps_group;
        private GLib.GenericArray<Gtk.Widget> dep_rows = new GLib.GenericArray<Gtk.Widget> ();
        private Adw.SwitchRow stick_enable_row;
        private Adw.ComboRow preset_row;
        private Gtk.Scale stick_speed_scale;
        private Adw.ComboRow accel_row;
        private Adw.ComboRow scroll_row;

        private Adw.ComboRow touchpad_mode_row;
        private Gtk.Scale touchpad_speed_scale;
        private Adw.SwitchRow touchpad_tap_row;
        private Adw.SwitchRow touchpad_dwt_row;

        private Adw.SwitchRow indicator_row;
        private Adw.SwitchRow background_row;
        private Adw.SwitchRow autostart_row;

        private bool syncing_ui = false;
        private bool force_quit = false;

        public Window (Adw.Application app, InputManager input_mgr, StatusNotifierService sni_svc) {
            Object (
                application: app,
                title: "Think-stick",
                default_width: 560,
                default_height: 680
            );
            this.input_mgr = input_mgr;
            this.sni_svc = sni_svc;
            build_ui ();
            sync_from_system ();

            this.input_mgr.state_changed.connect (() => {
                sync_from_system ();
            });
            this.sni_svc.watcher_availability_changed.connect ((avail) => {
                update_background_capability (avail);
            });
            this.close_request.connect (on_close_request);
        }

        public void prepare_quit () {
            force_quit = true;
            close ();
        }

        private bool on_close_request () {
            if (force_quit) return false;
            var settings = ThinkStick.Services.Settings.get_default ();
            if (settings.run_in_background && settings.show_panel_indicator && sni_svc.watcher_available) {
                set_visible (false);
                return true;
            }
            return false;
        }

        private void build_ui () {
            toast_overlay = new Adw.ToastOverlay ();
            var toolbar_view = new Adw.ToolbarView ();

            var header = new Adw.HeaderBar ();
            view_stack = new Adw.ViewStack ();

            var switcher = new Adw.ViewSwitcher () {
                stack = view_stack,
                policy = Adw.ViewSwitcherPolicy.WIDE
            };
            header.title_widget = switcher;

            var menu = new GLib.Menu ();
            menu.append ("Keyboard Shortcuts", "app.shortcuts");
            menu.append ("About Think-stick", "app.about");
            menu.append ("Quit", "app.quit");

            var menu_btn = new Gtk.MenuButton () {
                icon_name = "open-menu-symbolic",
                menu_model = menu,
                primary = true,
                tooltip_text = "Main Menu"
            };
            header.pack_end (menu_btn);
            toolbar_view.add_top_bar (header);

            // Page 1: TrackPoint Stick
            var stick_scroll = new Gtk.ScrolledWindow () {
                hscrollbar_policy = Gtk.PolicyType.NEVER
            };
            var stick_clamp = new Adw.Clamp () {
                maximum_size = 620,
                margin_top = 16,
                margin_bottom = 24,
                margin_start = 16,
                margin_end = 16
            };
            var stick_box = new Gtk.Box (Gtk.Orientation.VERTICAL, 16);

            status_banner = new Adw.Banner ("");
            status_banner.revealed = false;
            stick_box.append (status_banner);

            visualizer = new StickVisualizer ();
            stick_box.append (visualizer);

            var stick_group = new Adw.PreferencesGroup () {
                title = "TrackPoint Controls",
                description = "Live Wayland sensitivity, acceleration, and hardware toggle"
            };

            stick_enable_row = new Adw.SwitchRow () {
                title = "Enable TrackPoint",
                subtitle = "Toggle hardware input via kernel sysfs"
            };
            stick_enable_row.notify["active"].connect (() => {
                if (syncing_ui) return;
                bool target = stick_enable_row.active;
                input_mgr.set_trackpoint_enabled_async.begin (target, (obj, res) => {
                    bool ok = input_mgr.set_trackpoint_enabled_async.end (res);
                    if (!ok) {
                        sync_from_system ();
                        toast_overlay.add_toast (new Adw.Toast ("TrackPoint toggle cancelled or unavailable"));
                    } else {
                        sni_svc.update_trackpoint_state (target);
                        visualizer.pulse_deflection (target ? 14.0 : 0.0, 0.0);
                    }
                });
            });
            stick_group.add (stick_enable_row);

            preset_row = new Adw.ComboRow () {
                title = "Sensitivity Preset",
                model = new Gtk.StringList ({ "Precision", "Balanced", "Fast", "Custom" })
            };
            preset_row.notify["selected"].connect (() => {
                if (syncing_ui) return;
                string[] ids = { "precision", "balanced", "fast", "custom" };
                if (preset_row.selected < ids.length) {
                    input_mgr.apply_preset (ids[preset_row.selected]);
                    sync_from_system ();
                    visualizer.pulse_deflection (18.0, -10.0);
                }
            });
            stick_group.add (preset_row);

            var speed_row = new Adw.ActionRow () {
                title = "Pointer Speed",
                subtitle = "Drag slider or test the TrackPoint cap above"
            };
            stick_speed_scale = new Gtk.Scale.with_range (Gtk.Orientation.HORIZONTAL, -1.0, 1.0, 0.05) {
                hexpand = true,
                width_request = 180,
                valign = Gtk.Align.CENTER,
                draw_value = true
            };
            stick_speed_scale.value_changed.connect (() => {
                if (syncing_ui) return;
                input_mgr.set_stick_speed (stick_speed_scale.get_value ());
                ThinkStick.Services.Settings.get_default ().trackpoint_preset = "custom";
                visualizer.speed = stick_speed_scale.get_value ();
                sync_preset_dropdown ();
            });
            speed_row.add_suffix (stick_speed_scale);
            stick_group.add (speed_row);

            accel_row = new Adw.ComboRow () {
                title = "Acceleration Profile",
                model = new Gtk.StringList ({ "Default", "Flat (Linear)", "Adaptive" })
            };
            accel_row.notify["selected"].connect (() => {
                if (syncing_ui) return;
                string[] profiles = { "default", "flat", "adaptive" };
                if (accel_row.selected < profiles.length) {
                    input_mgr.set_stick_accel_profile (profiles[accel_row.selected]);
                    ThinkStick.Services.Settings.get_default ().trackpoint_preset = "custom";
                    visualizer.accel_profile = profiles[accel_row.selected];
                    sync_preset_dropdown ();
                }
            });
            stick_group.add (accel_row);

            scroll_row = new Adw.ComboRow () {
                title = "Middle-Button Scroll",
                model = new Gtk.StringList ({ "Default", "Disabled", "On Button Hold" })
            };
            scroll_row.notify["selected"].connect (() => {
                if (syncing_ui) return;
                string[] methods = { "default", "none", "on-button-down" };
                if (scroll_row.selected < methods.length) {
                    input_mgr.set_stick_scroll_method (methods[scroll_row.selected]);
                }
            });
            stick_group.add (scroll_row);

            stick_box.append (stick_group);

            deps_group = new Adw.PreferencesGroup () {
                title = "Missing Dependencies &amp; Setup",
                description = "Copy and run the command for your distro to enable all features",
                visible = false
            };
            stick_box.append (deps_group);

            stick_clamp.child = stick_box;
            stick_scroll.child = stick_clamp;
            view_stack.add_titled_with_icon (stick_scroll, "stick", "Stick", "input-mouse-symbolic");

            // Page 2: Touchpad
            var tp_page = new Adw.PreferencesPage ();
            var tp_group = new Adw.PreferencesGroup () {
                title = "Touchpad Controls",
                description = "Configure ThinkPad Touchpad alongside TrackPoint"
            };

            touchpad_mode_row = new Adw.ComboRow () {
                title = "Touchpad Mode",
                model = new Gtk.StringList ({ "Enabled", "Disabled", "Disabled on External Mouse" })
            };
            touchpad_mode_row.notify["selected"].connect (() => {
                if (syncing_ui) return;
                string[] modes = { "enabled", "disabled", "disabled-on-external-mouse" };
                if (touchpad_mode_row.selected < modes.length) {
                    input_mgr.set_touchpad_send_events (modes[touchpad_mode_row.selected]);
                }
            });
            tp_group.add (touchpad_mode_row);

            var tp_speed_row = new Adw.ActionRow () {
                title = "Touchpad Speed"
            };
            touchpad_speed_scale = new Gtk.Scale.with_range (Gtk.Orientation.HORIZONTAL, -1.0, 1.0, 0.05) {
                hexpand = true,
                width_request = 180,
                valign = Gtk.Align.CENTER,
                draw_value = true
            };
            touchpad_speed_scale.value_changed.connect (() => {
                if (syncing_ui) return;
                input_mgr.set_touchpad_speed (touchpad_speed_scale.get_value ());
            });
            tp_speed_row.add_suffix (touchpad_speed_scale);
            tp_group.add (tp_speed_row);

            touchpad_tap_row = new Adw.SwitchRow () {
                title = "Tap to Click"
            };
            touchpad_tap_row.notify["active"].connect (() => {
                if (syncing_ui) return;
                input_mgr.set_touchpad_tap_to_click (touchpad_tap_row.active);
            });
            tp_group.add (touchpad_tap_row);

            touchpad_dwt_row = new Adw.SwitchRow () {
                title = "Disable While Typing"
            };
            touchpad_dwt_row.notify["active"].connect (() => {
                if (syncing_ui) return;
                input_mgr.set_touchpad_dwt (touchpad_dwt_row.active);
            });
            tp_group.add (touchpad_dwt_row);

            tp_page.add (tp_group);
            view_stack.add_titled_with_icon (tp_page, "touchpad", "Touchpad", "input-touchpad-symbolic");

            // Page 3: Background & Panel Indicator
            var bg_page = new Adw.PreferencesPage ();
            var bg_group = new Adw.PreferencesGroup () {
                title = "GNOME Panel &amp; Background",
                description = "Tray indicator and login autostart settings"
            };

            indicator_row = new Adw.SwitchRow () {
                title = "Show GNOME Panel Indicator",
                subtitle = "Requires AppIndicator / StatusNotifier support in GNOME Shell"
            };
            indicator_row.notify["active"].connect (() => {
                if (syncing_ui) return;
                bool active = indicator_row.active;
                ThinkStick.Services.Settings.get_default ().show_panel_indicator = active;
                if (active) sni_svc.start ();
                else sni_svc.stop ();
            });
            bg_group.add (indicator_row);

            background_row = new Adw.SwitchRow () {
                title = "Run in Background on Close",
                subtitle = "Keep indicator running when window is closed"
            };
            background_row.notify["active"].connect (() => {
                if (syncing_ui) return;
                ThinkStick.Services.Settings.get_default ().run_in_background = background_row.active;
            });
            bg_group.add (background_row);

            autostart_row = new Adw.SwitchRow () {
                title = "Start Automatically on Login",
                subtitle = "Launch minimized to the panel indicator"
            };
            autostart_row.notify["active"].connect (() => {
                if (syncing_ui) return;
                AutostartService.set_autostart_enabled_async.begin (autostart_row.active, (obj, res) => {
                    bool ok = AutostartService.set_autostart_enabled_async.end (res);
                    if (!ok) {
                        sync_from_system ();
                        toast_overlay.add_toast (new Adw.Toast ("Failed to update autostart setting"));
                    }
                });
            });
            bg_group.add (autostart_row);

            bg_page.add (bg_group);
            view_stack.add_titled_with_icon (bg_page, "background", "Background", "preferences-system-symbolic");

            toolbar_view.content = view_stack;
            toast_overlay.child = toolbar_view;
            this.content = toast_overlay;
        }

        private void sync_from_system () {
            syncing_ui = true;
            var settings = ThinkStick.Services.Settings.get_default ();

            if (input_mgr.sysfs_access_denied) {
                status_banner.title = input_mgr.is_snap
                    ? "Connect hardware access: sudo snap connect think-stick:hardware-observe"
                    : "Permission denied reading /sys/class/input";
                status_banner.revealed = true;
                stick_enable_row.sensitive = false;
            } else if (!input_mgr.has_trackpoint ()) {
                status_banner.title = "No ThinkPad TrackPoint detected in /sys/class/input";
                status_banner.revealed = true;
                stick_enable_row.sensitive = false;
            } else if (input_mgr.gsettings_isolated) {
                status_banner.title = "Flatpak runtime lacks host dconf backend; use .deb/.rpm/AUR for live Wayland tuning";
                status_banner.revealed = true;
                stick_enable_row.sensitive = false;
            } else if (!input_mgr.helper_available) {
                status_banner.title = "Hardware disable requires native package (.deb/.rpm/AUR) Polkit helper";
                status_banner.revealed = true;
                stick_enable_row.sensitive = false;
            } else {
                status_banner.revealed = false;
                stick_enable_row.sensitive = true;
            }

            bool stick_gs_ok = input_mgr.stick_settings_available && !input_mgr.gsettings_isolated;
            preset_row.sensitive = stick_gs_ok;
            stick_speed_scale.sensitive = stick_gs_ok;
            accel_row.sensitive = stick_gs_ok;
            scroll_row.sensitive = stick_gs_ok;

            bool tp_gs_ok = input_mgr.touchpad_settings_available && !input_mgr.gsettings_isolated;
            touchpad_mode_row.sensitive = tp_gs_ok;
            touchpad_speed_scale.sensitive = tp_gs_ok;
            touchpad_tap_row.sensitive = tp_gs_ok;
            touchpad_dwt_row.sensitive = tp_gs_ok;

            sni_svc.update_toggle_availability (input_mgr.helper_available && input_mgr.has_trackpoint ());

            bool enabled = input_mgr.is_trackpoint_enabled ();
            stick_enable_row.active = enabled;
            visualizer.stick_enabled = enabled;

            double spd = input_mgr.get_stick_speed ();
            stick_speed_scale.set_value (spd);
            visualizer.speed = spd;

            string accel = input_mgr.get_stick_accel_profile ();
            accel_row.selected = (accel == "flat") ? 1 : ((accel == "adaptive") ? 2 : 0);
            visualizer.accel_profile = accel;

            string scroll = input_mgr.get_stick_scroll_method ();
            scroll_row.selected = (scroll == "none") ? 1 : ((scroll == "on-button-down") ? 2 : 0);

            sync_preset_dropdown ();

            string tp_mode = input_mgr.get_touchpad_send_events ();
            touchpad_mode_row.selected = (tp_mode == "disabled") ? 1 : ((tp_mode == "disabled-on-external-mouse") ? 2 : 0);
            touchpad_speed_scale.set_value (input_mgr.get_touchpad_speed ());
            touchpad_tap_row.active = input_mgr.get_touchpad_tap_to_click ();
            touchpad_dwt_row.active = input_mgr.get_touchpad_dwt ();

            indicator_row.active = settings.show_panel_indicator;
            background_row.active = settings.run_in_background;
            autostart_row.active = AutostartService.is_autostart_enabled ();
            update_background_capability (sni_svc.watcher_available);

            sni_svc.update_trackpoint_state (enabled);
            refresh_dependency_rows ();
            syncing_ui = false;
        }

        private void refresh_dependency_rows () {
            for (int i = 0; i < dep_rows.length; i++) {
                deps_group.remove (dep_rows[i]);
            }
            dep_rows.remove_range (0, dep_rows.length);

            var missing = DependencyChecker.check (input_mgr, sni_svc.watcher_available);
            deps_group.visible = (missing.length > 0);
            for (int i = 0; i < missing.length; i++) {
                var item = missing[i];
                string cmd = item.command;
                var row = new Adw.ActionRow () {
                    title = GLib.Markup.escape_text (item.label),
                    subtitle = GLib.Markup.escape_text (item.reason + "\n" + cmd)
                };
                var copy_btn = new Gtk.Button.from_icon_name ("edit-copy-symbolic") {
                    valign = Gtk.Align.CENTER,
                    tooltip_text = "Copy command"
                };
                copy_btn.add_css_class ("flat");
                copy_btn.clicked.connect (() => {
                    var display = Gdk.Display.get_default ();
                    if (display != null) {
                        display.get_clipboard ().set_text (cmd);
                        toast_overlay.add_toast (new Adw.Toast ("Command copied to clipboard"));
                    }
                });
                row.add_suffix (copy_btn);
                deps_group.add (row);
                dep_rows.add (row);
            }
        }

        private void sync_preset_dropdown () {
            string p = ThinkStick.Services.Settings.get_default ().trackpoint_preset;
            if (p == "precision") preset_row.selected = 0;
            else if (p == "balanced") preset_row.selected = 1;
            else if (p == "fast") preset_row.selected = 2;
            else preset_row.selected = 3;
        }

        private void update_background_capability (bool watcher_avail) {
            background_row.sensitive = watcher_avail;
            if (!watcher_avail) {
                indicator_row.subtitle = "StatusNotifierWatcher not detected — install AppIndicator extension in GNOME Shell";
                background_row.subtitle = "StatusNotifierWatcher not detected in GNOME Shell (window closes normally)";
            } else {
                indicator_row.subtitle = "Requires AppIndicator / StatusNotifier support in GNOME Shell";
                background_row.subtitle = "Keep indicator running when window is closed";
            }
            if (!syncing_ui) {
                refresh_dependency_rows ();
            }
        }
    }
}
