# Firewall and host auditing

AddPackage arch-audit # A utility like pkg-audit based on Arch Security Team data
AddPackage lynis # Security and system auditing tool to harden Unix/Linux systems
AddPackage nftables # Netfilter tables userspace tools
CopyFile /etc/nftables.conf
CreateLink /etc/systemd/system/multi-user.target.wants/nftables.service /usr/lib/systemd/system/nftables.service

# Password manager (Bitwarden desktop for SSH agent + CLI) and polkit agent for its system-auth prompts
AddPackage bitwarden # A secure and free password manager for all of your devices
AddPackage bitwarden-cli # The command line vault
AddPackage polkit-gnome # Legacy polkit authentication agent for GNOME
