/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

using ThinkStick.Services;

int main (string[] args) {
    Test.init (ref args);

    Test.add_func ("/thinkstick/pointing_stick_properties", () => {
        assert_true (InputManager.is_pointing_stick_properties ("21"));
        assert_true (InputManager.is_pointing_stick_properties ("0 20"));
        assert_false (InputManager.is_pointing_stick_properties ("5"));
        assert_false (InputManager.is_pointing_stick_properties ("0"));
        assert_false (InputManager.is_pointing_stick_properties (""));
    });

    Test.add_func ("/thinkstick/preset_mappings", () => {
        var p = InputManager.get_preset_values ("precision");
        assert_true (Math.fabs (p.speed - (-0.25)) < 0.001);
        assert_cmpstr (p.accel_profile, CompareOperator.EQ, "flat");

        var b = InputManager.get_preset_values ("balanced");
        assert_true (Math.fabs (b.speed - 0.25) < 0.001);
        assert_cmpstr (b.accel_profile, CompareOperator.EQ, "default");

        var f = InputManager.get_preset_values ("fast");
        assert_true (Math.fabs (f.speed - 0.65) < 0.001);
        assert_cmpstr (f.accel_profile, CompareOperator.EQ, "adaptive");
    });

    Test.add_func ("/thinkstick/settings_fallback", () => {
        var s = ThinkStick.Services.Settings.get_default ();
        assert_true (s.run_in_background);
        assert_true (s.show_panel_indicator);
        s.trackpoint_preset = "fast";
        assert_cmpstr (s.trackpoint_preset, CompareOperator.EQ, "fast");
    });

    return Test.run ();
}
