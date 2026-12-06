Name:           think-stick
Version:        1.0.0
Release:        1%{?dist}
Summary:        ThinkPad TrackPoint & Touchpad Manager for GNOME Wayland

License:        GPL-3.0-or-later
URL:            https://github.com/Antux912012/Think-stick
Source0:        think-stick-%{version}.tar.gz

BuildRequires:  gcc
BuildRequires:  meson >= 0.62.0
BuildRequires:  ninja-build
BuildRequires:  vala >= 0.56
BuildRequires:  gettext
BuildRequires:  desktop-file-utils
BuildRequires:  pkgconfig(gtk4) >= 4.18
BuildRequires:  pkgconfig(libadwaita-1) >= 1.8
BuildRequires:  pkgconfig(gio-2.0) >= 2.80

Requires:       hicolor-icon-theme
Requires:       polkit

%description
Think-stick is a native GTK4 and Libadwaita utility for tuning ThinkPad
TrackPoint sensitivity, acceleration profiles, middle-button scroll,
Touchpad settings, hardware TrackPoint inhibition, and GNOME panel status.

%prep
%autosetup -n think-stick-%{version}

%build
%meson
%meson_build

%install
%meson_install

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/io.github.Antux912012.ThinkStick.desktop

%files
%license COPYING
%doc README.md
%{_bindir}/think-stick
%{_libexecdir}/thinkstick-inhibit-helper
%{_datadir}/applications/io.github.Antux912012.ThinkStick.desktop
%{_datadir}/metainfo/io.github.Antux912012.ThinkStick.metainfo.xml
%{_datadir}/glib-2.0/schemas/io.github.Antux912012.ThinkStick.gschema.xml
%{_datadir}/polkit-1/actions/io.github.Antux912012.ThinkStick.policy
%{_datadir}/icons/hicolor/*/apps/io.github.Antux912012.ThinkStick*

%changelog
* Sun Dec 06 2026 Antonio De Gaetano <antux912012@users.noreply.github.com> - 1.0.0-1
- Initial release of Think-stick
