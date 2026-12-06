/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Widgets {

    /**
     * Interactive animated ThinkPad TrackPoint visualizer with Adw.SpringAnimation
     * spring-back physics and live sensitivity response curve preview.
     */
    public class StickVisualizer : Gtk.DrawingArea {
        private double _offset_x = 0.0;
        private double _offset_y = 0.0;
        private double _speed = 0.25;
        private string _accel_profile = "default";
        private bool _stick_enabled = true;

        private Adw.SpringAnimation? spring_x = null;
        private Adw.SpringAnimation? spring_y = null;

        public double speed {
            get { return _speed; }
            set { _speed = value; queue_draw (); }
        }

        public string accel_profile {
            get { return _accel_profile; }
            set { _accel_profile = value; queue_draw (); }
        }

        public bool stick_enabled {
            get { return _stick_enabled; }
            set {
                _stick_enabled = value;
                accessible_role = Gtk.AccessibleRole.STATUS;
                update_property (Gtk.AccessibleProperty.LABEL,
                    _stick_enabled ? "TrackPoint enabled visualizer" : "TrackPoint disabled visualizer");
                queue_draw ();
            }
        }

        public StickVisualizer () {
            add_css_class ("thinkstick-visualizer");
            content_height = 200;
            hexpand = true;
            set_draw_func (draw_cb);

            var drag = new Gtk.GestureDrag ();
            drag.drag_begin.connect ((sx, sy) => {
                if (spring_x != null) spring_x.pause ();
                if (spring_y != null) spring_y.pause ();
            });
            drag.drag_update.connect ((dx, dy) => {
                double max_r = 28.0;
                double dist = Math.sqrt (dx * dx + dy * dy);
                if (dist > max_r && dist > 0.001) {
                    _offset_x = dx * (max_r / dist);
                    _offset_y = dy * (max_r / dist);
                } else {
                    _offset_x = dx;
                    _offset_y = dy;
                }
                queue_draw ();
            });
            drag.drag_end.connect (() => {
                animate_spring_back ();
            });
            add_controller (drag);
        }

        public void pulse_deflection (double dx, double dy) {
            _offset_x = dx.clamp (-26.0, 26.0);
            _offset_y = dy.clamp (-26.0, 26.0);
            queue_draw ();
            animate_spring_back ();
        }

        private void animate_spring_back () {
            var gtk_settings = Gtk.Settings.get_default ();
            if (gtk_settings != null && !gtk_settings.gtk_enable_animations) {
                _offset_x = 0.0;
                _offset_y = 0.0;
                queue_draw ();
                return;
            }

            var params = new Adw.SpringParams (0.55, 1.0, 220.0);
            var target_x = new Adw.CallbackAnimationTarget ((val) => {
                _offset_x = val;
                queue_draw ();
            });
            var target_y = new Adw.CallbackAnimationTarget ((val) => {
                _offset_y = val;
                queue_draw ();
            });

            spring_x = new Adw.SpringAnimation (this, _offset_x, 0.0, params, target_x);
            spring_y = new Adw.SpringAnimation (this, _offset_y, 0.0, params, target_y);
            spring_x.play ();
            spring_y.play ();
        }

        private void draw_cb (Gtk.DrawingArea area, Cairo.Context cr, int width, int height) {
            double stick_cx = width * 0.30;
            double stick_cy = height * 0.50;

            // Draw G / H / B keycap silhouettes
            cr.set_source_rgba (0.45, 0.50, 0.58, 0.22);
            draw_rounded_rect (cr, stick_cx - 66, stick_cy - 54, 58, 50, 8);
            cr.fill ();
            draw_rounded_rect (cr, stick_cx + 8, stick_cy - 54, 58, 50, 8);
            cr.fill ();
            draw_rounded_rect (cr, stick_cx - 32, stick_cy + 10, 64, 46, 8);
            cr.fill ();

            // Keycap labels
            cr.set_source_rgba (0.85, 0.88, 0.92, 0.45);
            cr.select_font_face ("Sans", Cairo.FontSlant.NORMAL, Cairo.FontWeight.BOLD);
            cr.set_font_size (13);
            cr.move_to (stick_cx - 52, stick_cy - 26);
            cr.show_text ("G");
            cr.move_to (stick_cx + 44, stick_cy - 26);
            cr.show_text ("H");
            cr.move_to (stick_cx - 5, stick_cy + 42);
            cr.show_text ("B");

            // Socket ring
            cr.set_source_rgba (0.12, 0.14, 0.18, 0.85);
            cr.arc (stick_cx, stick_cy, 24, 0, Math.PI * 2);
            cr.fill ();

            // Animated TrackPoint Dome
            double cap_x = stick_cx + _offset_x;
            double cap_y = stick_cy + _offset_y;

            if (_stick_enabled) {
                cr.set_source_rgba (0.85, 0.16, 0.22, 0.96);
            } else {
                cr.set_source_rgba (0.45, 0.48, 0.52, 0.70);
            }
            cr.arc (cap_x, cap_y, 19, 0, Math.PI * 2);
            cr.fill ();

            // Dome stipples
            cr.set_source_rgba (1.0, 1.0, 1.0, _stick_enabled ? 0.55 : 0.25);
            for (int row = -1; row <= 1; row++) {
                for (int col = -1; col <= 1; col++) {
                    cr.arc (cap_x + col * 6.0, cap_y + row * 6.0, 1.5, 0, Math.PI * 2);
                    cr.fill ();
                }
            }

            // Right side: Response Curve Preview
            double gx = width * 0.54;
            double gy = 26.0;
            double gw = width * 0.40;
            double gh = height - 52.0;
            if (gw < 80) return;

            cr.set_source_rgba (0.5, 0.55, 0.62, 0.25);
            cr.set_line_width (1.0);
            draw_rounded_rect (cr, gx, gy, gw, gh, 8);
            cr.stroke ();

            double gain = 1.0 + (_speed * 0.65);
            if (_stick_enabled) {
                cr.set_source_rgba (0.53, 0.75, 0.82, 0.95);
            } else {
                cr.set_source_rgba (0.55, 0.55, 0.55, 0.5);
            }
            cr.set_line_width (2.5);
            int steps = 32;
            for (int i = 0; i <= steps; i++) {
                double t = (double) i / steps;
                double y_norm = t;
                if (_accel_profile == "adaptive") {
                    y_norm = Math.pow (t, 1.35 / gain);
                } else if (_accel_profile == "flat") {
                    y_norm = (t * gain).clamp (0.0, 1.0);
                } else {
                    y_norm = (t * (0.75 + 0.25 * t) * gain).clamp (0.0, 1.0);
                }
                double px = gx + 10 + t * (gw - 20);
                double py = gy + gh - 10 - y_norm * (gh - 20);
                if (i == 0) cr.move_to (px, py);
                else cr.line_to (px, py);
            }
            cr.stroke ();

            cr.set_source_rgba (0.8, 0.84, 0.88, 0.65);
            cr.set_font_size (11);
            cr.move_to (gx + 10, gy + 16);
            cr.show_text ("Response Curve (%s)".printf (_accel_profile));
        }

        private static void draw_rounded_rect (Cairo.Context cr, double x, double y, double w, double h, double r) {
            cr.new_sub_path ();
            cr.arc (x + w - r, y + r, r, -Math.PI / 2, 0);
            cr.arc (x + w - r, y + h - r, r, 0, Math.PI / 2);
            cr.arc (x + r, y + h - r, r, Math.PI / 2, Math.PI);
            cr.arc (x + r, y + r, r, Math.PI, 3 * Math.PI / 2);
            cr.close_path ();
        }
    }
}
