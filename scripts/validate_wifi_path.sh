#!/usr/bin/env bash
set -euo pipefail

IFACE="${1:-wlo1}"
URL="${2:-https://api.github.com}"

need() {
	command -v "$1" >/dev/null 2>&1 || {
		echo "missing command: $1" >&2
		exit 1
	}
}

need nmcli
need ip
need ping
need curl

echo "Interface: ${IFACE}"
echo

echo "Device status:"
nmcli device status
echo

echo "Interface details:"
nmcli device show "${IFACE}" | grep -E 'GENERAL.CONNECTION|GENERAL.STATE|IP4.ADDRESS|IP4.GATEWAY|IP4.DNS' || true
echo

echo "Default routes:"
ip route | grep '^default' || true
echo

default_count="$(ip route | grep -c '^default' || true)"
if [[ "${default_count}" -gt 1 ]]; then
	echo "Warning: multiple default routes detected."
	echo "Traffic may leave through another interface while Wi-Fi still shows connected."
	echo
fi

gateway="$(nmcli -g IP4.GATEWAY device show "${IFACE}" | head -n1)"
if [[ -n "${gateway}" ]]; then
	echo "Gateway ping (${gateway}):"
	ping -I "${IFACE}" -c 5 "${gateway}" || true
	echo
fi

if command -v resolvectl >/dev/null 2>&1; then
	echo "Resolver view for ${IFACE}:"
	resolvectl status "${IFACE}" || true
	echo
fi

echo "HTTP check (${URL}):"
curl --interface "${IFACE}" -I --max-time 10 "${URL}" || true
