#!/usr/bin/env bash
set -euo pipefail

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
	cat <<'EOF'
Usage: sudo ./scripts/rollback_mt7927_bluetooth_fix.sh

Removes the Bluetooth overlay modules from /lib/modules/<kernel>/updates/bluetooth
or restores any prior overlay backups, then reloads Bluetooth.
EOF
	exit 0
fi

KVER="${KVER:-$(uname -r)}"
MODULE_ROOT="/lib/modules/${KVER}"

restore_or_remove() {
	local dst="$1"
	local backup="${dst}.orig-codex"

	if [[ -f "${backup}" ]]; then
		echo "+ restoring ${dst}"
		sudo mv "${backup}" "${dst}"
	elif [[ -f "${dst}" ]]; then
		echo "+ removing ${dst}"
		sudo rm -f "${dst}"
	fi
}

restore_or_remove "${MODULE_ROOT}/updates/bluetooth/btusb.ko"
restore_or_remove "${MODULE_ROOT}/updates/bluetooth/btmtk.ko"

sudo depmod -a "${KVER}"
sudo systemctl stop bluetooth || true
sudo modprobe -r btusb btmtk || true
sudo modprobe btusb
sleep 2
sudo systemctl start bluetooth || true

echo
echo "Bluetooth rollback complete."
modinfo -n btusb || true
modinfo -n btmtk || true
hciconfig -a 2>/dev/null || true
