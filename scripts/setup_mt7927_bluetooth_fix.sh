#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'EOF'
Usage: sudo ./scripts/setup_mt7927_bluetooth_fix.sh

Optional environment variables:
  KVER=<kernel-version>     Build/install for a specific kernel.
  SOURCE_TREE=<path>        Override the local patched Bluetooth source tree.
  FIRMWARE_SOURCE=<path>    Install missing MT6639 Bluetooth firmware from a Windows package,
                            raw mtkbt.dat/mtkwlan.dat, or extracted directory.

This installer:
  - installs the required MT6639 Bluetooth firmware if missing
  - builds the vendored btusb and btmtk modules
  - overlays them into /lib/modules/<kernel>/updates/bluetooth
  - reloads Bluetooth and verifies that hci0 is usable
EOF
}

KVER="${KVER:-$(uname -r)}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SOURCE_TREE="${SOURCE_TREE:-${REPO_ROOT}/vendor/mediatek-mt7927-2.4/drivers/bluetooth}"
MODULE_ROOT="/lib/modules/${KVER}"
FIRMWARE_SOURCE="${FIRMWARE_SOURCE:-}"
BT_FW_PATH="/lib/firmware/mediatek/mt6639/BT_RAM_CODE_MT6639_2_1_hdr.bin"

run_sudo() {
	echo "+ $*"
	sudo "$@"
}

backup_overlay_if_present() {
	local dst="$1"
	local backup="${dst}.orig-codex"

	if [[ -f "${dst}" && ! -f "${backup}" ]]; then
		run_sudo cp "${dst}" "${backup}"
	fi
}

firmware_present() {
	[[ -f "${BT_FW_PATH}" ]]
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
	usage
	exit 0
fi

run_sudo apt-get update
run_sudo apt-get install -y \
	build-essential \
	linux-headers-"${KVER}" \
	python3 \
	zstd

if ! firmware_present; then
	if [[ -n "${FIRMWARE_SOURCE}" ]]; then
		"${SCRIPT_DIR}/install_mt7927_bluetooth_firmware.sh" "${FIRMWARE_SOURCE}"
	else
		echo "Missing MT6639 Bluetooth firmware:" >&2
		echo "  ${BT_FW_PATH}" >&2
		echo >&2
		echo "Provide it via:" >&2
		echo "  sudo FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_bluetooth_fix.sh" >&2
		echo >&2
		echo "Or install it first with:" >&2
		echo "  ./scripts/install_mt7927_bluetooth_firmware.sh /path/to/windows-driver-package" >&2
		exit 1
	fi
fi

if [[ ! -d "${SOURCE_TREE}" ]]; then
	echo "missing source tree: ${SOURCE_TREE}" >&2
	exit 1
fi

make -C "/lib/modules/${KVER}/build" M="${SOURCE_TREE}" modules

run_sudo mkdir -p "${MODULE_ROOT}/updates/bluetooth"
backup_overlay_if_present "${MODULE_ROOT}/updates/bluetooth/btusb.ko"
backup_overlay_if_present "${MODULE_ROOT}/updates/bluetooth/btmtk.ko"

run_sudo cp "${SOURCE_TREE}/btusb.ko" "${MODULE_ROOT}/updates/bluetooth/btusb.ko"
run_sudo cp "${SOURCE_TREE}/btmtk.ko" "${MODULE_ROOT}/updates/bluetooth/btmtk.ko"
run_sudo depmod -a "${KVER}"

run_sudo systemctl stop bluetooth || true
run_sudo modprobe -r btusb btmtk || true
run_sudo modprobe btusb
sleep 3
run_sudo systemctl start bluetooth
sleep 2

echo
echo "Verification:"
modinfo -n btusb || true
modinfo -n btmtk || true
echo
hciconfig -a 2>/dev/null || true
echo
bluetoothctl show || true
