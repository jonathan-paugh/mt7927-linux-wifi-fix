# MT7927 / MT7925E Wi-Fi Fix For Ubuntu 24.04

This repository documents and automates a working Linux fix for machines that ship
with the MediaTek MT7927 combo module and expose the Wi-Fi side as PCI ID
`14c3:7927` through the `mt7925e` driver.

It was validated on:

- Ubuntu 24.04 with kernel `6.14.0-37-generic`
- Lenovo Legion Pro 7 class hardware
- Wi-Fi device `14c3:7927`
- Bluetooth USB device `0489:e0fa`
- real WPA2 association, DHCP lease, DNS resolution, and HTTP traffic on `wlo1`

## Symptoms

On stock Ubuntu, the kernel sees the adapter and binds `mt7925e`, but no Wi-Fi
interface appears. Typical logs look like:

- `Failed to get patch semaphore`
- `hardware init failed`
- firmware download timeouts during `mt7925e` initialization

You will usually see:

- `lspci -nnk` showing `Kernel driver in use: mt7925e`
- no `wlan*` or `wlo*` interface in `ip link`
- no Wi-Fi device in `nmcli device status`

## Root Cause

The problem is not "no Linux driver exists".

The stock Ubuntu driver stack can detect the hardware, but the packaged `mt76`
driver set in `/lib/modules/<kernel>/updates/mt76` is too old for this MT7927
variant and fails during firmware bring-up. A maintained out-of-tree MT7927 DKMS
project exists, but on Ubuntu `6.14` it needs a few compatibility shims before it
will build cleanly. On top of that, Ubuntu's module search order prefers
`updates/mt76` over a plain DKMS install in `updates/dkms`, so a successful DKMS
build alone is not enough.

This repository fixes all three parts:

1. Start from `jetm/mediatek-mt7927-dkms`.
2. Apply a small Ubuntu `6.14` compatibility patch and build Wi-Fi-only modules.
3. Overlay the resulting modules into Ubuntu's preferred `updates/mt76` path.

## What The Fix Changes

- Disables the Bluetooth part of the DKMS build, because the immediate target is
  Wi-Fi and the Bluetooth side needs newer headers on Ubuntu `6.14`.
- Applies Ubuntu `6.14` compatibility changes for:
  - newer page-pool helpers
  - newer NPU-related includes
  - newer mac80211 callback signatures
  - workqueue and timer helper API differences
- Builds and installs patched `mt76`, `mt76-connac-lib`, `mt792x-lib`,
  `mt7925-common`, and `mt7925e`.
- Backs up Ubuntu's packaged module files and replaces them with the patched
  versions.
- Refreshes `depmod` and `initramfs`.

## Quick Start

Run:

```bash
sudo ./scripts/setup_mt7927_ubuntu_fix.sh
```

After the script completes, verify:

```bash
nmcli device status
nmcli device wifi list --rescan yes
journalctl -k -b | grep -E 'MT7927 raw CHIPID|WM Firmware Version|renamed from wlan0'
./scripts/validate_wifi_path.sh wlo1
```

Expected result:

- a Wi-Fi interface such as `wlo1`
- visible access points in `nmcli device wifi list`
- kernel log lines like:
  - `MT7927 raw CHIPID=0x0000, forcing chip=0x7927`
  - `WM Firmware Version: ...`
  - `wlo1: renamed from wlan0`

Optional connection tuning after the link comes up:

```bash
nmcli connection modify <ssid> connection.auth-retries 3
nmcli connection modify <ssid> 802-11-wireless.powersave 2
```

Those settings were useful on the validated machine to make post-association
traffic more reliable.

## Rollback

To restore the original Ubuntu modules:

```bash
sudo ./scripts/rollback_mt7927_ubuntu_fix.sh
```

## Files

- `patches/ubuntu-6.14-mt7927-wifi-only.patch`
  - compatibility patch applied to the upstream MT7927 DKMS source tree
- `scripts/setup_mt7927_ubuntu_fix.sh`
  - end-to-end installer
- `scripts/rollback_mt7927_ubuntu_fix.sh`
  - restore original Ubuntu modules
- `scripts/validate_wifi_path.sh`
  - validate that the Wi-Fi interface itself, not some other default route, is
    carrying traffic

## Troubleshooting

If the adapter associates, gets DHCP, and still looks "broken", check these in
order:

1. Confirm the Wi-Fi path, not just link state:

```bash
./scripts/validate_wifi_path.sh wlo1
```

2. If Ethernet is also connected on the same LAN, disconnect it while testing:

```bash
nmcli device disconnect enp6s0
```

This matters because a wired default route can mask whether Wi-Fi is actually
working, and having both interfaces active on the same subnet can trigger IP
conflict or ARP confusion during testing. On the validated machine this showed up
in NetworkManager as a conflict on the Wi-Fi lease while Ethernet was also active
on the same LAN.

3. Apply the per-connection tuning:

```bash
nmcli connection modify <ssid> connection.auth-retries 3
nmcli connection modify <ssid> 802-11-wireless.powersave 2
nmcli connection down <ssid>
nmcli connection up <ssid>
```

4. Validate with more than ICMP:

- ping the local gateway
- resolve DNS on the Wi-Fi interface
- fetch a real HTTP endpoint over the Wi-Fi interface

The validated system could complete WPA2 auth, DHCP, DNS, and HTTP successfully
even when public ICMP still showed intermittent loss.

## Notes

- This repository targets Ubuntu `24.04` with kernel `6.14.x`.
- The setup script installs `dkms`, kernel headers, `zstd`, `curl`, `python3`,
  `git`, and `patch` if needed.
- The script keeps backups as `*.orig-codex` beside the replaced modules.
- Secure Boot was disabled on the validated machine. If Secure Boot is enabled on
  your system, unsigned modules may need enrollment or signing changes.
- The fix path here focuses on Wi-Fi. Bluetooth is intentionally left alone.
- The validated system still showed some intermittent ICMP loss to public IPs.
  That appears consistent with the known MT7927 retry/retransmission weakness in
  the current firmware/driver stack and is not a reliable indicator that the
  Wi-Fi link is unusable.
- Simultaneous Ethernet and Wi-Fi on the same IPv4 subnet can produce misleading
  results even when the Wi-Fi connection is healthy. Treat gateway reachability
  and interface-bound HTTP traffic as stronger signals than public ICMP alone.

## High-Level Explanation

At a high level, the fix worked because the hardware was never missing from
Linux. The kernel already knew the PCI device and tried to drive it. The failure
was in the firmware handshake during early initialization, which pointed to a
driver support gap rather than missing detection.

The solution was to replace Ubuntu's older `mt76/mt7925e` implementation with a
newer MT7927-capable one, then backport that code just enough to compile on
Ubuntu's `6.14` kernel. Once that patched module stack actually became the one
the system loaded, firmware initialization succeeded and the adapter registered
as `wlo1`.

## Upstream Base And References

- https://github.com/jetm/mediatek-mt7927-dkms
- https://github.com/openwrt/mt76/issues/927
