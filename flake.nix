# SPDX-FileCopyrightText: 2026 Antonio De Gaetano <antux912012@users.noreply.github.com>
# SPDX-License-Identifier: GPL-3.0-or-later
{
  description = "Think-stick — ThinkPad TrackPoint & Touchpad Manager for GNOME Wayland";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      supportedSystems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs supportedSystems;
    in
    {
      packages = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.stdenv.mkDerivation {
            pname = "think-stick";
            version = "0.0.3";

            src = self;

            nativeBuildInputs = with pkgs; [
              meson
              ninja
              pkg-config
              vala
              gettext
              wrapGAppsHook4
              desktop-file-utils
              appstream-glib
            ];

            buildInputs = with pkgs; [
              glib
              gtk4
              libadwaita
              gsettings-desktop-schemas
            ];

            mesonFlags = [
              "-Dbuildtype=release"
            ];

            meta = with pkgs.lib; {
              description = "Native GTK4 & Libadwaita ThinkPad TrackPoint and Touchpad manager for GNOME Wayland";
              homepage = "https://github.com/Antux912012/Think-stick";
              license = licenses.gpl3Plus;
              mainProgram = "think-stick";
              platforms = platforms.linux;
            };
          };
        });

      devShells = forAllSystems (system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            inputsFrom = [ self.packages.${system}.default ];
            packages = with pkgs; [
              gdb
              git
            ];
          };
        });
    };
}
