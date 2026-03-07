#!/usr/bin/env bash
set -euo pipefail

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
	cat <<'EOF'
Usage: sudo ./scripts/rollback_mt7927_ubuntu_fix.sh

Restores any *.orig-codex module backups created by the installer, removes the
MT7927 DKMS package, refreshes depmod/initramfs, and reloads mt7925e.
EOF
	exit 0
fi

KVER="${KVER:-$(uname -r)}"
PKG_NAME="mediatek-mt7927"
PKG_VER="2.4"
MODULE_ROOT="/lib/modules/${KVER}"

restore_backup() {
	local dst="$1"
	local backup="${dst}.orig-codex"

	if [[ -f "${backup}" ]]; then
		echo "+ restoring ${dst}"
		sudo mv "${backup}" "${dst}"
	fi
}

restore_backup "${MODULE_ROOT}/updates/mt76/mt76.ko"
restore_backup "${MODULE_ROOT}/updates/mt76/mt76-connac-lib.ko"
restore_backup "${MODULE_ROOT}/updates/mt76/mt792x-lib.ko"
restore_backup "${MODULE_ROOT}/updates/mt76/mt7925/mt7925-common.ko"
restore_backup "${MODULE_ROOT}/updates/mt76/mt7925/mt7925e.ko"

sudo rm -f /etc/depmod.d/zz-mt7927-dkms.conf
sudo dkms remove -m "${PKG_NAME}" -v "${PKG_VER}" --all || true
sudo depmod -a "${KVER}"
sudo update-initramfs -u -k "${KVER}"
sudo modprobe -r mt7925e mt7925_common mt792x_lib mt76_connac_lib mt76 || true
sudo modprobe mt7925e || true

echo
echo "Rollback complete."
nmcli device status || true
