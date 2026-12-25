/* Copyright (c) 2026 Antonio De Gaetano
 * SPDX-License-Identifier: GPL-3.0-or-later */

namespace ThinkStick.Services {

    public class DependencyItem : GLib.Object {
        public string label { get; construct; }
        public string reason { get; construct; }
        public string command { get; construct; }

        public DependencyItem (string label, string reason, string command) {
            Object (label: label, reason: reason, command: command);
        }
    }

    public class DependencyChecker : GLib.Object {
        public static string detect_distro_family () {
            string content = "";
            string[] paths = { "/etc/os-release", "/usr/lib/os-release" };
            foreach (string p in paths) {
                if (GLib.FileUtils.test (p, GLib.FileTest.EXISTS)) {
                    try {
                        if (GLib.FileUtils.get_contents (p, out content)) break;
                    } catch (GLib.FileError e) {
                        // Try next fallback path.
                    }
                }
            }
            string lower = content.down ();
            if (lower.contains ("nixos")) return "nixos";
            if (lower.contains ("arch") || lower.contains ("cachyos") || lower.contains ("manjaro") || lower.contains ("endeavouros")) return "arch";
            if (lower.contains ("fedora") || lower.contains ("rhel") || lower.contains ("centos") || lower.contains ("rocky") || lower.contains ("alma") || lower.contains ("nobara")) return "fedora";
            if (lower.contains ("opensuse") || lower.contains ("suse")) return "suse";
            if (lower.contains ("alpine")) return "alpine";
            if (lower.contains ("debian") || lower.contains ("ubuntu") || lower.contains ("mint") || lower.contains ("pop") || lower.contains ("elementary")) return "debian";
            return "generic";
        }

        public static string get_distro_display_name (string family) {
            switch (family) {
                case "debian": return "Debian / Ubuntu";
                case "fedora": return "Fedora / RHEL";
                case "arch": return "Arch / CachyOS";
                case "suse": return "openSUSE";
                case "alpine": return "Alpine Linux";
                case "nixos": return "NixOS";
                default: return "Linux";
            }
        }

        public static string get_polkit_install_command (string family) {
            switch (family) {
                case "debian": return "sudo apt install policykit-1 pkexec";
                case "fedora": return "sudo dnf install polkit";
                case "arch": return "sudo pacman -S polkit";
                case "suse": return "sudo zypper install polkit";
                case "alpine": return "sudo apk add polkit";
                case "nixos": return "nix-env -iA nixpkgs.polkit";
                default: return "Install the 'polkit' package using your distro package manager";
            }
        }

        public static string get_appindicator_install_command (string family) {
            switch (family) {
                case "debian": return "sudo apt install gnome-shell-extension-appindicator";
                case "fedora": return "sudo dnf install gnome-shell-extension-appindicator";
                case "arch": return "sudo pacman -S gnome-shell-extension-appindicator";
                case "suse": return "sudo zypper install gnome-shell-extension-appindicator";
                case "nixos": return "Add pkgs.gnomeExtensions.appindicator to environment.systemPackages";
                default: return "Install 'AppIndicator and KStatusNotifierItem Support' for GNOME Shell";
            }
        }

        public static GLib.GenericArray<DependencyItem> check (InputManager input_mgr, bool watcher_available) {
            var missing = new GLib.GenericArray<DependencyItem> ();
            string family = detect_distro_family ();

            if (input_mgr.is_snap && input_mgr.sysfs_access_denied) {
                missing.add (new DependencyItem (
                    "Snap Hardware Observe Plug",
                    "Required to detect your ThinkPad TrackPoint in /sys/class/input",
                    "sudo snap connect think-stick:hardware-observe"
                ));
            } else if (!input_mgr.sandboxed && GLib.Environment.find_program_in_path ("pkexec") == null) {
                missing.add (new DependencyItem (
                    "Polkit / pkexec (%s)".printf (get_distro_display_name (family)),
                    "Required for authorized TrackPoint hardware enable/disable",
                    get_polkit_install_command (family)
                ));
            }

            if (Settings.get_default ().show_panel_indicator && !watcher_available) {
                missing.add (new DependencyItem (
                    "GNOME AppIndicator Extension (%s)".printf (get_distro_display_name (family)),
                    "Optional — enables the top panel TrackPoint indicator",
                    get_appindicator_install_command (family)
                ));
            }

            return missing;
        }
    }
}
