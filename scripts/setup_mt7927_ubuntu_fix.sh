#!/usr/bin/env bash
set -euo pipefail

KVER="${KVER:-$(uname -r)}"
PKG_NAME="mediatek-mt7927"
PKG_VER="2.4"
UPSTREAM_REPO="${UPSTREAM_REPO:-https://github.com/jetm/mediatek-mt7927-dkms.git}"
WORKDIR="${WORKDIR:-$(pwd)/.work/mediatek-mt7927-dkms}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PATCH_FILE="${REPO_ROOT}/patches/ubuntu-6.14-mt7927-wifi-only.patch"
INSTALL_ROOT="/usr/src/${PKG_NAME}-${PKG_VER}"
MODULE_ROOT="/lib/modules/${KVER}"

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

require_cmd git
require_cmd patch
require_cmd zstd
require_cmd sudo

run_sudo apt-get update
run_sudo apt-get install -y \
	build-essential \
	curl \
	dkms \
	git \
	linux-headers-"${KVER}" \
	patch \
	python3 \
	zstd

mkdir -p "$(dirname "${WORKDIR}")"

if [[ ! -d "${WORKDIR}/.git" ]]; then
	git clone --depth 1 "${UPSTREAM_REPO}" "${WORKDIR}"
fi

pushd "${WORKDIR}" >/dev/null
make download
make sources
run_sudo make install
popd >/dev/null

if [[ ! -d "${INSTALL_ROOT}" ]]; then
	echo "expected installed source tree missing: ${INSTALL_ROOT}" >&2
	exit 1
fi

run_sudo patch -N -p1 -d "${INSTALL_ROOT}" < "${PATCH_FILE}" || true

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
journalctl -k -b --no-pager | grep -E 'MT7927 raw CHIPID|WM Firmware Version|renamed from wlan0' | tail -n 10 || true

