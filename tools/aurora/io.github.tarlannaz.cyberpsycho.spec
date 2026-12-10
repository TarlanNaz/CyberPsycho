Name: io.github.tarlannaz.cyberpsycho
Version: 1.0.0
Release: 1
Summary: CyberPsycho game prototype
Group: Amusements/Games
License: Proprietary
URL: https://github.com/TarlanNaz/CyberPsycho
ExclusiveArch: aarch64 armv7hl
Source0: cyberpsycho.pck
Source1: godot.sailfish.opt.arm64
Source2: godot.sailfish.opt.arm
Source3: %{name}.desktop
Source4: icon-86.png
Source5: icon-108.png
Source6: icon-128.png
Source7: icon-172.png

%global debug_package %{nil}
# Готовые ARM-шаблоны упаковываются без постобработки.
%global __os_install_post %{nil}

%description
CyberPsycho is a 3D game prototype built with Godot.

%prep
%build
%install
%ifarch aarch64
install -D -m 755 "%{SOURCE1}" "%{buildroot}%{_bindir}/%{name}"
%else
install -D -m 755 "%{SOURCE2}" "%{buildroot}%{_bindir}/%{name}"
%endif
install -D -m 644 "%{SOURCE0}" "%{buildroot}%{_datadir}/%{name}/cyberpsycho.pck"
install -D -m 644 "%{SOURCE3}" "%{buildroot}%{_datadir}/applications/%{name}.desktop"
install -D -m 644 "%{SOURCE4}" "%{buildroot}%{_datadir}/icons/hicolor/86x86/apps/%{name}.png"
install -D -m 644 "%{SOURCE5}" "%{buildroot}%{_datadir}/icons/hicolor/108x108/apps/%{name}.png"
install -D -m 644 "%{SOURCE6}" "%{buildroot}%{_datadir}/icons/hicolor/128x128/apps/%{name}.png"
install -D -m 644 "%{SOURCE7}" "%{buildroot}%{_datadir}/icons/hicolor/172x172/apps/%{name}.png"

%files
%{_bindir}/%{name}
%{_datadir}/%{name}/
%{_datadir}/applications/%{name}.desktop
%{_datadir}/icons/hicolor/*/apps/%{name}.png
