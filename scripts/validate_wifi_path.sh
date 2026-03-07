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

have_cmd() {
	command -v "$1" >/dev/null 2>&1
}

read_text_file() {
	local path="$1"

	if [[ -r "${path}" ]]; then
		cat "${path}"
	elif have_cmd sudo && sudo -n test -r "${path}" 2>/dev/null; then
		sudo cat "${path}"
	else
		return 1
	fi
}

phy_name_for_iface() {
	local phy_path

	phy_path="$(readlink -f "/sys/class/net/${IFACE}/phy80211" 2>/dev/null || true)"
	[[ -n "${phy_path}" ]] || return 1
	basename "${phy_path}"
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

if have_cmd iw; then
	echo "Wi-Fi link:"
	iw dev "${IFACE}" link || true
	echo

	echo "Wi-Fi station summary:"
	iw dev "${IFACE}" station dump 2>/dev/null | \
		grep -E 'signal:|signal avg:|tx bitrate:|rx bitrate:|tx retries:|tx failed:|beacon loss:' || true
	echo

	echo "Power-save state:"
	iw dev "${IFACE}" get power_save || true
	echo

	country_line="$(iw reg get 2>/dev/null | awk '/^country / { print; exit }')"
	if [[ -n "${country_line}" ]]; then
		echo "Regulatory domain:"
		echo "${country_line}"
		if [[ "${country_line}" == country\ 00:* ]]; then
			echo "Warning: world regulatory domain is still active."
			echo "Set the correct country on the AP/client side before final performance tuning."
		fi
		echo
	fi
fi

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

phy_name="$(phy_name_for_iface || true)"
if [[ -n "${phy_name}" ]]; then
	mt76_dir="/sys/kernel/debug/ieee80211/${phy_name}/mt76"
	if runtime_pm="$(read_text_file "${mt76_dir}/runtime-pm" 2>/dev/null)"; then
		echo "mt76 runtime PM:"
		echo "runtime-pm=${runtime_pm}"
		echo "deep-sleep=$(read_text_file "${mt76_dir}/deep-sleep" 2>/dev/null || echo '?')"
		read_text_file "${mt76_dir}/runtime_pm_stats" 2>/dev/null || true
		echo
	fi

	if read_text_file "${mt76_dir}/tx_stats" >/tmp/mt7927-validate-tx-stats.$$ 2>/dev/null; then
		echo "mt76 TX stats:"
		grep -E 'BA miss count|AMSDU pack count' /tmp/mt7927-validate-tx-stats.$$ || true
		echo
	fi
	rm -f /tmp/mt7927-validate-tx-stats.$$
fi

echo "HTTP check (${URL}):"
curl --interface "${IFACE}" -I --max-time 10 "${URL}" || true
