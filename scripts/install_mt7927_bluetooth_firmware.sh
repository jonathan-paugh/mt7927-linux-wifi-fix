#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'EOF'
Usage: ./scripts/install_mt7927_bluetooth_firmware.sh <windows-driver-archive|mtkbt.dat|mtkwlan.dat|extracted-dir>

Installs the MT7927 / MT6639 Bluetooth firmware blob required by the vendored
Bluetooth fix on the bluetooth-exploration branch.

Optional environment variables:
  FIRMWARE_ROOT=<path>   Override the firmware root (default: /lib/firmware).
EOF
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
EXTRACT_SCRIPT="${SCRIPT_DIR}/extract_mt7927_bluetooth_firmware.py"
FIRMWARE_ROOT="${FIRMWARE_ROOT:-/lib/firmware}"
INPUT_PATH="${1:-}"

need() {
	command -v "$1" >/dev/null 2>&1 || {
		echo "missing command: $1" >&2
		exit 1
	}
}

run_root() {
	if [[ "${EUID}" -eq 0 ]]; then
		"$@"
	elif [[ -e "${FIRMWARE_ROOT}" && -w "${FIRMWARE_ROOT}" ]]; then
		"$@"
	elif [[ ! -e "${FIRMWARE_ROOT}" && -w "$(dirname "${FIRMWARE_ROOT}")" ]]; then
		"$@"
	else
		sudo "$@"
	fi
}

if [[ "${INPUT_PATH}" == "-h" || "${INPUT_PATH}" == "--help" || -z "${INPUT_PATH}" ]]; then
	usage
	[[ -n "${INPUT_PATH}" ]] || exit 1
	exit 0
fi

need python3

tmpdir="$(mktemp -d)"
cleanup() {
	rm -rf "${tmpdir}"
}
trap cleanup EXIT

python3 "${EXTRACT_SCRIPT}" "${INPUT_PATH}" "${tmpdir}"

run_root mkdir -p "${FIRMWARE_ROOT}/mediatek/mt6639"
run_root install -m 0644 \
	"${tmpdir}/BT_RAM_CODE_MT6639_2_1_hdr.bin" \
	"${FIRMWARE_ROOT}/mediatek/mt6639/BT_RAM_CODE_MT6639_2_1_hdr.bin"

echo
echo "Installed Bluetooth firmware:"
echo "  ${FIRMWARE_ROOT}/mediatek/mt6639/BT_RAM_CODE_MT6639_2_1_hdr.bin"
