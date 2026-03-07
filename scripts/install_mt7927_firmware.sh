#!/usr/bin/env bash
set -euo pipefail

usage() {
	cat <<'EOF'
Usage: ./scripts/install_mt7927_firmware.sh <windows-driver-archive|mtkwlan.dat|extracted-dir>

Installs the MT7927 / MT6639 Wi-Fi firmware blobs required by the patched
driver. The input can be:
  - a Windows driver archive that contains mtkwlan.dat
  - a raw mtkwlan.dat file
  - an already-extracted directory that contains mtkwlan.dat somewhere inside it

Optional environment variables:
  FIRMWARE_ROOT=<path>   Override the firmware root (default: /lib/firmware).

The script installs the Wi-Fi blobs into:
  <firmware-root>/mediatek/mt7927/
and also writes compatibility copies into:
  <firmware-root>/mediatek/mt7925/
EOF
}

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
EXTRACT_SCRIPT="${SCRIPT_DIR}/extract_mt7927_firmware.py"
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

if [[ ! -f "${EXTRACT_SCRIPT}" ]]; then
	echo "missing extraction helper: ${EXTRACT_SCRIPT}" >&2
	exit 1
fi

tmpdir="$(mktemp -d)"
cleanup() {
	rm -rf "${tmpdir}"
}
trap cleanup EXIT

python3 "${EXTRACT_SCRIPT}" "${INPUT_PATH}" "${tmpdir}"

for subdir in mt7927 mt7925; do
	run_root mkdir -p "${FIRMWARE_ROOT}/mediatek/${subdir}"
	run_root install -m 0644 \
		"${tmpdir}/WIFI_MT6639_PATCH_MCU_2_1_hdr.bin" \
		"${FIRMWARE_ROOT}/mediatek/${subdir}/WIFI_MT6639_PATCH_MCU_2_1_hdr.bin"
	run_root install -m 0644 \
		"${tmpdir}/WIFI_RAM_CODE_MT6639_2_1.bin" \
		"${FIRMWARE_ROOT}/mediatek/${subdir}/WIFI_RAM_CODE_MT6639_2_1.bin"
done

echo
echo "Installed Wi-Fi firmware:"
echo "  ${FIRMWARE_ROOT}/mediatek/mt7927/WIFI_MT6639_PATCH_MCU_2_1_hdr.bin"
echo "  ${FIRMWARE_ROOT}/mediatek/mt7927/WIFI_RAM_CODE_MT6639_2_1.bin"
echo "  ${FIRMWARE_ROOT}/mediatek/mt7925/WIFI_MT6639_PATCH_MCU_2_1_hdr.bin"
echo "  ${FIRMWARE_ROOT}/mediatek/mt7925/WIFI_RAM_CODE_MT6639_2_1.bin"
