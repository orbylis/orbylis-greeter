
Name:           oculus-greeter
Version:        27.0
Release:        %autorelease -b 22
Summary:        Login screen of Oculus Desktop
License:        GPL-3.0-or-later AND GPL-2.0-or-later AND LGPL-2.1-or-later
URL:            https://github.com/oculus-desktop/oculus-greeter
# This spec lives in the source repository; the archive is "git archive" of the released commit
Source0:        %{name}-%{version}.tar.gz

BuildRequires:  meson
BuildRequires:  xorg-x11-server-Xvfb
BuildRequires:  dbus-daemon
BuildRequires:  pam-devel
BuildRequires:  gcc
BuildRequires:  vala
BuildRequires:  gettext
BuildRequires:  desktop-file-utils
BuildRequires:  libappstream-glib
BuildRequires:  sassc
BuildRequires:  git
BuildRequires:  pkgconfig(accountsservice)
BuildRequires:  pkgconfig(gee-0.8)
BuildRequires:  pkgconfig(gio-2.0)
BuildRequires:  pkgconfig(glib-2.0)
BuildRequires:  pkgconfig(gobject-2.0)
BuildRequires:  pkgconfig(granite-7)
BuildRequires:  pkgconfig(gtk4)
BuildRequires:  pkgconfig(gtk4-wayland)
BuildRequires:  pkgconfig(libadwaita-1)
BuildRequires:  pkgconfig(json-glib-1.0)
BuildRequires:  pkgconfig(wayland-client)
BuildRequires:  pkgconfig(wayland-scanner)
BuildRequires:  pkgconfig(libmutter-51)
BuildRequires:  pkgconfig(mutter-mtk-51)
BuildRequires:  pkgconfig(mutter-cogl-51)
BuildRequires:  pkgconfig(mutter-clutter-51)
BuildRequires:  pkgconfig(gtk+-3.0)

%description
The screen where people pick their account and sign in.

It originated at elementary OS (https://github.com/elementary/greeter) and is
now maintained by Oculus Desktop.

%prep
%autosetup

%build
%meson 
%meson_build

%install
%meson_install
%find_lang com.oculusdesktop.greeter

%check
# as the repositories' CI runs them: a virtual X display, no accessibility bus, software rendering
export LANG=C.UTF-8 NO_AT_BRIDGE=1 GTK_A11Y=none GSK_RENDERER=cairo GSETTINGS_BACKEND=memory GDK_BACKEND=x11
export XDG_RUNTIME_DIR="$(mktemp -d)"
xvfb-run -a -s '-screen 0 1280x800x24' dbus-run-session -- meson test -C %{_vpath_builddir} --print-errorlogs --timeout-multiplier 3

%files -f com.oculusdesktop.greeter.lang
%license LICENSE
%{_bindir}/com.oculusdesktop.greeter
%{_bindir}/com.oculusdesktop.greeter-session-manager
%{_datadir}/applications/com.oculusdesktop.greeter.desktop
%{_datadir}/com.oculusdesktop.greeter/
%{_datadir}/glib-2.0/schemas/com.oculusdesktop.greeter.gschema.xml
%{_datadir}/icons/hicolor/48x48/apps/com.oculusdesktop.greeter.settings.svg
%{_datadir}/icons/hicolor/48x48@2/apps/com.oculusdesktop.greeter.settings.svg
%{_metainfodir}/com.oculusdesktop.greeter.metainfo.xml

%changelog
%autochangelog
