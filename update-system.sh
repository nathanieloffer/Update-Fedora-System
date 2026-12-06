#!/bin/bash

set -e

# Ask for sudo password upfront and keep it alive during the script
sudo -v
while true; do sudo -n true; sleep 60; kill -0 "$$" || exit; done 2>/dev/null &

echo "=== 1. Updating DNF Packages ==="
sudo dnf upgrade -y

echo "=== 2. Updating Flatpaks ==="
flatpak update --noninteractive -y
flatpak uninstall --unused --noninteractive -y

echo "=== 3. Checking Hardware Firmware ==="
sudo fwupdmgr refresh --force || true
# Capture fwupdmgr exit code (0 = updated/reboot likely needed, 2 = no updates)
FWUPD_EXIT=0
sudo fwupdmgr update -y || FWUPD_EXIT=$?

echo "=== 4. Cleaning Up Old Packages ==="
sudo dnf autoremove -y

echo "=== 5. Checking Reboot Status ==="
NEEDS_REBOOT=false

# Check if DNF updated the kernel, glibc, systemd, etc.
# (In Fedora's DNF5, needs-restarting is built-in; exit code 1 means reboot required)
if ! dnf needs-restarting -r >/dev/null 2>&1; then
    NEEDS_REBOOT=true
fi

# Check if firmware was updated (exit code 0 from fwupdmgr update)
if [ "$FWUPD_EXIT" -eq 0 ]; then
    NEEDS_REBOOT=true
fi

if [ "$NEEDS_REBOOT" = true ]; then
    echo "⚠️  A system reboot is required to finish applying kernel, core, or firmware updates."
    read -p "Would you like to reboot now? (y/N): " REBOOT_CHOICE
    if [[ "$REBOOT_CHOICE" =~ ^[Yy]$ ]]; then
        sudo systemctl reboot
    else
        echo "Reboot skipped. Remember to restart when convenient."
    fi
else
    echo "✅ System is up to date. No reboot required."
fi
