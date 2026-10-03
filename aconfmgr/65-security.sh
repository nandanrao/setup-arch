# Firewall and host auditing

AddPackage arch-audit # A utility like pkg-audit based on Arch Security Team data
AddPackage lynis # Security and system auditing tool to harden Unix/Linux systems
AddPackage nftables # Netfilter tables userspace tools
CopyFile /etc/nftables.conf
CreateLink /etc/systemd/system/multi-user.target.wants/nftables.service /usr/lib/systemd/system/nftables.service
