# Power and hibernation. Read hibernation.md before touching this.

AddPackage acpi # Client for battery, power, and thermal readings
AddPackage brightnessctl # Lightweight brightness control tool
CopyFile /etc/UPower/UPower.conf
CopyFile /etc/systemd/homed.conf
CreateDir /etc/systemd/logind.conf.d
CopyFile /etc/systemd/logind.conf.d/10-hibernate.conf
CreateDir /etc/systemd/sleep.conf.d
CopyFile /etc/systemd/sleep.conf.d/10-hibernate.conf
CopyFile /usr/lib/systemd/system-sleep/btintel-pcie 755
# The hook skips reloading within suspend-then-hibernate; this reloads once at the end.
CopyFile /etc/systemd/system/btintel-pcie-reload.service
CreateLink /etc/systemd/system/suspend-then-hibernate.target.wants/btintel-pcie-reload.service /etc/systemd/system/btintel-pcie-reload.service
# Touchpad comes back from hibernation in mouse mode (no taps/clicks/gestures); rebind it.
CopyFile /usr/lib/systemd/system-sleep/touchpad-rebind 755
