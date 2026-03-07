#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'EOF'
Usage: sudo ./scripts/setup_mt7927_ubuntu_fix.sh

Optional environment variables:
  KVER=<kernel-version>     Build/install for a specific kernel.
  SOURCE_TREE=<path>        Override the local patched driver source tree.
  FIRMWARE_SOURCE=<path>    Install missing MT6639 firmware from a Windows package,
                            raw mtkwlan.dat, or extracted directory.
  SKIP_HW_CHECK=1           Skip the MT7927 hardware presence check.

This installer:
  - installs the required MT6639 Wi-Fi firmware if missing
  - copies the vendored patched MT7927 driver source tree into /usr/src
  - builds and installs the driver through DKMS
  - overlays the resulting modules into /lib/modules/<kernel>/updates/mt76
  - installs low-latency NetworkManager Wi-Fi defaults
EOF
}

KVER="${KVER:-$(uname -r)}"
PKG_NAME="mediatek-mt7927"
PKG_VER="2.4"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
SOURCE_TREE="${SOURCE_TREE:-${REPO_ROOT}/vendor/${PKG_NAME}-${PKG_VER}}"
INSTALL_ROOT="/usr/src/${PKG_NAME}-${PKG_VER}"
MODULE_ROOT="/lib/modules/${KVER}"
FIRMWARE_SOURCE="${FIRMWARE_SOURCE:-}"
SKIP_HW_CHECK="${SKIP_HW_CHECK:-0}"
FW_PATCH_PATH="/lib/firmware/mediatek/mt7927/WIFI_MT6639_PATCH_MCU_2_1_hdr.bin"
FW_RAM_PATH="/lib/firmware/mediatek/mt7927/WIFI_RAM_CODE_MT6639_2_1.bin"

require_cmd() {
	command -v "$1" >/dev/null 2>&1 || {
		echo "missing command: $1" >&2
		exit 1
	}
}

run_sudo() {
	echo "+ $*"
	sudo "$@"
}

install_nm_wifi_defaults() {
	run_sudo mkdir -p /etc/NetworkManager/conf.d
	cat <<'EOF' | run_sudo tee /etc/NetworkManager/conf.d/90-mt7927-wifi.conf >/dev/null
[connection]
wifi.powersave=2
EOF
	run_sudo systemctl reload NetworkManager || true
}

have_mt7927() {
	local devpath

	for devpath in /sys/bus/pci/devices/*; do
		[[ -f "${devpath}/vendor" && -f "${devpath}/device" ]] || continue
		if [[ "$(cat "${devpath}/vendor")" == "0x14c3" && "$(cat "${devpath}/device")" == "0x7927" ]]; then
			return 0
		fi
	done

	return 1
}

backup_and_replace() {
	local src_zst="$1"
	local dst_ko="$2"
	local backup="${dst_ko}.orig-codex"

	if [[ -f "${dst_ko}" && ! -f "${backup}" ]]; then
		run_sudo cp "${dst_ko}" "${backup}"
	fi

	run_sudo mkdir -p "$(dirname "${dst_ko}")"
	run_sudo sh -c "zstd -d -c '${src_zst}' > '${dst_ko}'"
}

firmware_present() {
	[[ -f "${FW_PATCH_PATH}" && -f "${FW_RAM_PATH}" ]]
}

if [[ "${1:-}" == "-h" || "${1:-}" == "--help" ]]; then
	usage
	exit 0
fi

require_cmd zstd
require_cmd sudo

if [[ "${SKIP_HW_CHECK}" != "1" ]] && ! have_mt7927; then
	echo "No MT7927 PCI device (14c3:7927) detected." >&2
	echo "If you are preparing another root filesystem intentionally, rerun with SKIP_HW_CHECK=1." >&2
	exit 1
fi

run_sudo apt-get update
run_sudo apt-get install -y \
	build-essential \
	curl \
	dkms \
	iw \
	linux-headers-"${KVER}" \
	python3 \
	zstd

if ! firmware_present; then
	if [[ -n "${FIRMWARE_SOURCE}" ]]; then
		"${SCRIPT_DIR}/install_mt7927_firmware.sh" "${FIRMWARE_SOURCE}"
	else
		echo "Missing MT6639 Wi-Fi firmware:" >&2
		echo "  ${FW_PATCH_PATH}" >&2
		echo "  ${FW_RAM_PATH}" >&2
		echo >&2
		echo "Provide a Windows MT7927 driver package, raw mtkwlan.dat, or extracted directory via:" >&2
		echo "  sudo FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_ubuntu_fix.sh" >&2
		echo >&2
		echo "Or install firmware first with:" >&2
		echo "  ./scripts/install_mt7927_firmware.sh /path/to/windows-driver-package" >&2
		exit 1
	fi
fi

if [[ ! -d "${SOURCE_TREE}" ]]; then
	echo "missing source tree: ${SOURCE_TREE}" >&2
	exit 1
fi

install_nm_wifi_defaults

run_sudo rm -rf "${INSTALL_ROOT}"
run_sudo mkdir -p "$(dirname "${INSTALL_ROOT}")"
run_sudo cp -a "${SOURCE_TREE}" "${INSTALL_ROOT}"

run_sudo dkms remove -m "${PKG_NAME}" -v "${PKG_VER}" --all || true
run_sudo dkms add -m "${PKG_NAME}" -v "${PKG_VER}"
run_sudo dkms build -m "${PKG_NAME}" -v "${PKG_VER}"
run_sudo dkms install -m "${PKG_NAME}" -v "${PKG_VER}" --force

backup_and_replace \
	"${MODULE_ROOT}/updates/dkms/mt76.ko.zst" \
	"${MODULE_ROOT}/updates/mt76/mt76.ko"
backup_and_replace \
	"${MODULE_ROOT}/updates/dkms/mt76-connac-lib.ko.zst" \
	"${MODULE_ROOT}/updates/mt76/mt76-connac-lib.ko"
backup_and_replace \
	"${MODULE_ROOT}/updates/dkms/mt792x-lib.ko.zst" \
	"${MODULE_ROOT}/updates/mt76/mt792x-lib.ko"
backup_and_replace \
	"${MODULE_ROOT}/updates/dkms/mt7925-common.ko.zst" \
	"${MODULE_ROOT}/updates/mt76/mt7925/mt7925-common.ko"
backup_and_replace \
	"${MODULE_ROOT}/updates/dkms/mt7925e.ko.zst" \
	"${MODULE_ROOT}/updates/mt76/mt7925/mt7925e.ko"

cat <<'EOF' | run_sudo tee /etc/depmod.d/zz-mt7927-dkms.conf >/dev/null
search updates/dkms updates ubuntu built-in
EOF

run_sudo depmod -a "${KVER}"
run_sudo update-initramfs -u -k "${KVER}"

run_sudo modprobe -r mt7925e mt7925_common mt792x_lib mt76_connac_lib mt76 || true
run_sudo modprobe mt7925e

sleep 5

echo
echo "Verification:"
nmcli device status || true
echo
iw dev || true
echo
journalctl -k -b --no-pager | grep -E 'MT7927 raw CHIPID|WM Firmware Version|renamed from wlan0' | tail -n 10 || true
