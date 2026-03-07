# MT7927 / MT7925E Wi-Fi Fix For Ubuntu 24.04

This repository packages a working Wi-Fi fix for machines that ship with the
MediaTek MT7927 combo module and expose the Wi-Fi side as PCI ID `14c3:7927`
through the `mt7925e` driver.

The repository contains:

- a vendored patched MT7927 driver source snapshot under `vendor/`
- an end-to-end installer that builds and installs that local source tree
- a firmware installer that extracts the required MT6639 Wi-Fi blobs from a
  user-supplied Windows package or `mtkwlan.dat`
- a rollback script that restores the previous module files
- a validation script that confirms traffic is actually leaving over the Wi-Fi
  interface
- installation and troubleshooting documentation for reproducing the fix on
  another machine

It was validated on:

- Ubuntu 24.04 with kernel `6.14.0-37-generic`
- Lenovo Legion Pro 7 class hardware
- Wi-Fi device `14c3:7927`
- Bluetooth USB device `0489:e0fa`
- real WPA2 association, DHCP lease, DNS resolution, and HTTP traffic on `wlo1`

## Status

This fix was validated on a live system with:

- successful WPA2 association
- DHCP lease acquisition
- DNS resolution on `wlo1`
- HTTP traffic explicitly bound to `wlo1`

The repo is intended to be usable by someone starting from a fresh Ubuntu
install, not only on the original test machine.

It does not rely on the earlier `wifi_module` attempt. The only external input a
fresh user still needs is a Windows MT7927 driver package to extract the
required MT6639 firmware, because those blobs are not redistributed here.

## Symptoms

On the affected machine, the kernel sees the adapter and binds `mt7925e`, but
Wi-Fi initialization fails. Typical logs look like:

- `Failed to get patch semaphore`
- `hardware init failed`
- firmware download timeouts during `mt7925e` initialization

You will usually see:

- `lspci -nnk` showing `Kernel driver in use: mt7925e`
- no `wlan*` or `wlo*` interface in `ip link`
- no Wi-Fi device in `nmcli device status`

## Root Cause

The situation on this machine had three distinct layers, and the earlier README
collapsed them together too aggressively:

1. Stock Ubuntu's in-tree `mt7925e` module was missing MT7927 support.
2. This machine already had an earlier custom `wifi_module` backport installed in
   `/lib/modules/<kernel>/updates/mt76`.
3. That earlier custom stack still failed during firmware bring-up, so Wi-Fi
   never came up.

The evidence for that distinction is concrete:

- Stock Ubuntu's signed in-tree `mt7925e.ko.zst` only advertises PCI aliases for
  `14c3:0717` and `14c3:7925`, not `14c3:7927`.
- The older custom module previously installed on this machine did advertise
  `14c3:7927` and MT6639 firmware names, which matches the earlier local project
  in `a separate local wifi_module working directory`.
- That older custom stack still produced repeated `Failed to get patch semaphore`
  and `hardware init failed` logs during firmware download.

So this repository is not merely "patching stock Linux support". It replaces an
already-existing but incomplete MT7927 backport with a newer working one.

This repository fixes all of the remaining gaps:

1. Vendor a newer MT7927-capable driver base derived from
   `jetm/mediatek-mt7927-dkms`.
2. Keep the Ubuntu `6.14` compatibility changes already applied in-tree.
3. Build that local patched source and install the modules where Ubuntu will
   actually prefer them at load time.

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

## Repository Layout

- `README.md`
  - overview, scope, quick start, and troubleshooting summary
- `INSTALL.md`
  - full installation guide for a fresh machine
- `FIRMWARE.md`
  - how to extract and install the required MT6639 Wi-Fi firmware from a
    user-supplied Windows package
- `HISTORY.md`
  - what existed before this repo, and how this fix differs from the earlier
    non-working attempt
- `patches/ubuntu-6.14-mt7927-wifi-only.patch`
  - reference diff showing the Ubuntu `6.14` compatibility changes that were
    applied to the vendored source snapshot
- `vendor/mediatek-mt7927-2.4`
  - vendored patched driver source tree used by the installer
- `scripts/setup_mt7927_ubuntu_fix.sh`
  - one-command installer
- `scripts/install_mt7927_firmware.sh`
  - extract and install the required MT6639 Wi-Fi firmware
- `scripts/extract_mt7927_firmware.py`
  - extraction helper for archives, raw `mtkwlan.dat`, or extracted folders
- `scripts/rollback_mt7927_ubuntu_fix.sh`
  - restore the previous module state
- `scripts/validate_wifi_path.sh`
  - verify that Wi-Fi, not some other default route, is carrying traffic

## Historical Context

Before this repository existed, the machine already had a serious in-progress
attempt under `a separate local wifi_module working directory`.

That earlier project matters because it means the final fix here was not starting
from zero. It had already:

- patched the `mt76/mt7925e` stack to bind to PCI ID `14c3:7927`
- installed custom modules into `/lib/modules/<kernel>/updates/mt76`
- added MT6639 firmware handling
- documented the failing firmware-download path in `STATUS.md` and
  `diag/install-last.log`

Its failure mode was still the same critical wall:

- driver binds
- hardware registers are reachable
- firmware download starts
- `PATCH_SEM_CONTROL` / patch semaphore times out
- initialization aborts before a Wi-Fi interface is registered

This repository's working result therefore should be understood as a replacement
for that earlier non-working backport, not as the first ever MT7927 experiment on
the machine.

## Quick Start

Run:

```bash
sudo FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

For the full walkthrough, including prerequisites, rollback, and the local
source-tree layout, see [`INSTALL.md`](INSTALL.md). Firmware-specific details are
in [`FIRMWARE.md`](FIRMWARE.md).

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
  and other build prerequisites if needed.
- The required MT6639 Wi-Fi firmware is not shipped in this repository. Instead,
  the repo includes a documented extraction/install flow from a user-supplied
  Windows MT7927 driver package.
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

At a high level, the fix worked because the earlier custom MT7927 driver attempt
had already proven the basic direction: this card wants an `mt7925e`-family
driver with MT7927/MT6639-specific support, not a completely unrelated Linux
driver. The remaining failure was that the older backport still stalled during
firmware initialization.

The working fix replaced that older custom stack with a newer MT7927-capable
driver base, kept the Ubuntu `6.14` kernel API adjustments in a vendored local
source tree, and made sure the resulting modules were installed in the exact
`updates/mt76` path that Ubuntu prefers over the in-tree copy. Once that newer
replacement won the module load order, firmware initialization completed and the
adapter registered as `wlo1`.

## Upstream Base And References

- https://github.com/jetm/mediatek-mt7927-dkms
- https://github.com/openwrt/mt76/issues/927

Additional background for the earlier local attempt is summarized in
[`HISTORY.md`](HISTORY.md).
