# Installation Guide

This repository installs the Linux-side MT7927 Wi-Fi fix from its own vendored
source tree. A fresh Ubuntu machine does not need any earlier local driver
attempt. The only external input still required is firmware from a vendor
Windows package.

## Requirements

- Ubuntu `24.04`
- kernel `6.14.x`
- Secure Boot disabled, or custom module signing handled separately
- temporary internet access for `apt` if build dependencies are missing
- a vendor Windows package containing `mtkwlan.dat` or an extracted copy of it

Optional hardware check:

```bash
lspci -nn | grep -i '14c3:7927'
```

## Clone The Repo

```bash
git clone https://github.com/MarcEspuna/mt7927-linux-wifi-fix.git
cd mt7927-linux-wifi-fix
```

## Install Wi-Fi

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

The installer:

- installs missing build dependencies
- installs `iw` for validation
- installs the required Wi-Fi firmware if it is missing
- copies the vendored source tree into `/usr/src/mediatek-mt7927-2.4`
- builds and installs the DKMS package
- overlays the resulting modules into `/lib/modules/<kernel>/updates/mt76`
- writes `/etc/NetworkManager/conf.d/90-mt7927-wifi.conf` with
  `wifi.powersave=2`
- refreshes `depmod` and `initramfs`
- reloads `mt7925e`
- keeps MT7927 runtime PM and deep sleep disabled by default in the installed
  driver

If you want to install Wi-Fi firmware first as a separate step:

```bash
./scripts/install_mt7927_firmware.sh /path/to/vendor-windows-package
sudo ./scripts/setup_mt7927_ubuntu_fix.sh
```

Useful options:

```bash
sudo KVER=<kernel-version> FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
sudo SKIP_HW_CHECK=1 FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

## Verify Wi-Fi

```bash
nmcli device status
journalctl -k -b | grep -E 'MT7927 raw CHIPID|WM Firmware Version|renamed from wlan0'
iw dev wlo1 link
iw dev wlo1 get power_save
sudo ./scripts/validate_wifi_path.sh wlo1
```

Expected signs:

- a Wi-Fi interface such as `wlo1`
- traffic validation succeeds over `wlo1`
- power save is reported as `off`
- `runtime-pm=0` and `deep-sleep=0` appear in the validation output

Example connection:

```bash
nmcli device wifi connect "<ssid>" password "<password>" ifname wlo1
```

If association works but traffic is unreliable:

```bash
nmcli connection modify "<ssid>" connection.auth-retries 3
nmcli connection down "<ssid>"
nmcli connection up "<ssid>"
```

If Ethernet is active on the same LAN, it can mask Wi-Fi validation. Disconnect
Ethernet while testing or bind test traffic explicitly to `wlo1`.

## Persistence

- Wi-Fi is installed through DKMS, so it should survive normal reboots and be
  rebuilt for future kernel updates.
- The separate Bluetooth fix survives normal reboots on the current kernel, but
  it is installed per-kernel rather than through DKMS. If you move to a new
  kernel, rerun the Bluetooth setup script for that kernel.

## Rollback

```bash
sudo ./scripts/rollback_mt7927_ubuntu_fix.sh
```

## Current Limits

- Wi-Fi is validated on Ubuntu `24.04` / `6.14.x`, not across all kernels.
- Long-duration soak testing across multiple APs still needs more coverage.
- If `iw reg get` reports `country 00`, fix the AP/client regulatory country
  before treating performance tuning as final.
