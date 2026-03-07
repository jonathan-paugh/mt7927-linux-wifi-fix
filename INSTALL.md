# Installation Guide

This guide is for Ubuntu `24.04` systems with a MediaTek MT7927 Wi-Fi device
exposed as PCI ID `14c3:7927`.

## What This Repo Installs

This repository now includes the patched driver source tree directly under:

`vendor/mediatek-mt7927-2.4`

The installer therefore does not depend on an earlier local `wifi_module`
attempt, and it does not need to fetch the MT7927 driver tree from GitHub at
install time.

The one external input you still need is a Windows MT7927 driver package, raw
`mtkwlan.dat`, or extracted Windows driver directory so the required MT6639
firmware can be installed locally. The repository includes the extraction and
install scripts for that flow; it does not redistribute the firmware blobs.

Instead, the installer:

1. copies the vendored patched driver tree into `/usr/src/mediatek-mt7927-2.4`
2. builds and installs the modules through DKMS
3. overlays the resulting modules into `/lib/modules/<kernel>/updates/mt76`
4. refreshes `depmod` and `initramfs`

That last overlay step matters because Ubuntu prefers `updates/mt76` over a
plain DKMS location in `updates/dkms`.

## Before You Start

- Use Ubuntu `24.04` with a `6.14.x` kernel.
- Make sure Secure Boot is disabled, or be prepared to sign/enroll custom
  kernel modules.
- Have temporary internet access for `apt` package installation if the required
  build dependencies are not already present. Ethernet or USB tethering is fine.
- Obtain a Windows MT7927 driver package that contains `mtkwlan.dat`, or extract
  that file from your vendor-supplied package ahead of time.
- Confirm the device is the expected one:

```bash
lspci -nn | grep -i '14c3:7927'
```

## Install

Clone the repository and run the installer:

```bash
git clone https://github.com/MarcEspuna/mt7927-linux-wifi-fix.git
cd mt7927-linux-wifi-fix
sudo FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

If the machine uses a different kernel than the currently running one, you can
override it:

```bash
sudo KVER=<kernel-version> FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

If you intentionally want to prepare another root filesystem or package the
driver tree on a machine that does not currently have the hardware present:

```bash
sudo SKIP_HW_CHECK=1 FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

## What To Expect

The installer will:

- install build dependencies with `apt`
- install the required MT6639 Wi-Fi firmware from your supplied Windows package,
  `mtkwlan.dat`, or extracted directory if it is not already present
- copy the vendored source tree from `vendor/mediatek-mt7927-2.4`
- install that source tree into `/usr/src/mediatek-mt7927-2.4`
- build and install the DKMS package
- copy the resulting modules into `/lib/modules/<kernel>/updates/mt76`
- reload `mt7925e`

The compatibility changes are already present in the vendored tree. The patch
file is kept in the repo only as a reference diff.

If you prefer to install firmware as a separate explicit step first, use:

```bash
./scripts/install_mt7927_firmware.sh /path/to/windows-driver-package
sudo ./scripts/setup_mt7927_ubuntu_fix.sh
```

See [`FIRMWARE.md`](FIRMWARE.md) for accepted input formats and details.

## Verify

After installation:

```bash
nmcli device status
nmcli device wifi list --rescan yes
journalctl -k -b | grep -E 'MT7927 raw CHIPID|WM Firmware Version|renamed from wlan0'
./scripts/validate_wifi_path.sh wlo1
```

Good signs:

- a Wi-Fi interface such as `wlo1` exists
- nearby access points show up in `nmcli device wifi list`
- kernel logs mention:
  - `MT7927 raw CHIPID=0x0000, forcing chip=0x7927`
  - `WM Firmware Version: ...`
  - `wlo1: renamed from wlan0`

## Connect To Wi-Fi

Example:

```bash
nmcli device wifi connect "<ssid>" password "<password>" ifname wlo1
```

If connection reliability is poor right after association, apply the tuning that
worked on the validated machine:

```bash
nmcli connection modify "<ssid>" connection.auth-retries 3
nmcli connection modify "<ssid>" 802-11-wireless.powersave 2
nmcli connection down "<ssid>"
nmcli connection up "<ssid>"
```

## Common Test Trap

If Ethernet is plugged in on the same LAN, Linux may keep preferring the wired
default route and make Wi-Fi tests look broken even when the association
succeeded.

During validation, disconnect Ethernet or explicitly bind test traffic to
`wlo1`.

## Rollback

To restore the previous module state:

```bash
sudo ./scripts/rollback_mt7927_ubuntu_fix.sh
```

This restores the `*.orig-codex` backups, removes the DKMS package, refreshes
module dependencies, rebuilds the initramfs, and reloads `mt7925e`.

## Limits

- This repo focuses on Wi-Fi, not Bluetooth.
- The fix is validated on Ubuntu `24.04` with kernel `6.14.x`.
- Some intermittent public ICMP loss may still exist even when Wi-Fi is
  otherwise usable for DHCP, DNS, and HTTP traffic.
- The vendored source snapshot is derived from `jetm/mediatek-mt7927-dkms` plus
  the Ubuntu `6.14` compatibility changes needed on the validated system.
