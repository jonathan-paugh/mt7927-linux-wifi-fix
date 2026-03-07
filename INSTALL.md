# Installation Guide

This repository installs the Linux-side MT7927 fixes from its own vendored
source tree. A fresh Ubuntu machine does not need any earlier local driver
attempt. The only external input still required is firmware from a vendor
Windows package.

## Requirements

- Ubuntu `24.04`
- kernel `6.14.x`
- Secure Boot disabled, or custom module signing handled separately
- temporary internet access for `apt` if build dependencies are missing
- a vendor Windows package containing:
  - `mtkwlan.dat` for Wi-Fi
  - `mtkbt.dat` for Bluetooth
  - or an extracted directory containing those files

Optional hardware checks:

```bash
lspci -nn | grep -i '14c3:7927'
lsusb | grep -i '0489:e0fa'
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

The Wi-Fi installer:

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

Useful Wi-Fi installer options:

```bash
sudo KVER=<kernel-version> FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
sudo SOURCE_TREE=/path/to/source-tree FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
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

Expected Wi-Fi signs:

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

## Install Bluetooth

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

The Bluetooth installer:

- installs missing build dependencies
- installs the required Bluetooth firmware if it is missing
- builds the vendored `btusb` and `btmtk` modules
- overlays them into `/lib/modules/<kernel>/updates/bluetooth`
- refreshes `depmod`
- reloads Bluetooth services and modules

If you want to install Bluetooth firmware first:

```bash
./scripts/install_mt7927_bluetooth_firmware.sh /path/to/vendor-windows-package
sudo ./scripts/setup_mt7927_bluetooth_fix.sh
```

Useful Bluetooth installer options:

```bash
sudo KVER=<kernel-version> FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
sudo SOURCE_TREE=/path/to/bluetooth-source FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

## Verify Bluetooth

```bash
hciconfig -a
bluetoothctl show
bluetoothctl --timeout 10 scan on
```

Expected Bluetooth signs:

- `hci0` is `UP RUNNING`
- a real Bluetooth address is present
- `bluetoothctl show` reports a default controller
- nearby devices appear during scanning

## Install Both

If you want both fixes on the same machine:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

Run Wi-Fi first and Bluetooth second.

## Persistence

- Wi-Fi is installed through DKMS, so it should survive normal reboots and be
  rebuilt automatically for future kernel updates.
- Bluetooth survives normal reboots on the current kernel, but it is installed
  per-kernel rather than through DKMS. If you move to a new kernel, rerun the
  Bluetooth setup script for that kernel.

## Rollback

Wi-Fi:

```bash
sudo ./scripts/rollback_mt7927_ubuntu_fix.sh
```

Bluetooth:

```bash
sudo ./scripts/rollback_mt7927_bluetooth_fix.sh
```

## Current Limits

- Wi-Fi is validated on Ubuntu `24.04` / `6.14.x`, not across all kernels.
- Wi-Fi quality is still AP/regulatory-environment dependent.
- If `iw reg get` reports `country 00`, fix the AP/client regulatory country
  before treating Wi-Fi tuning as final.
- Bluetooth is validated for controller bring-up and discovery.
- Bluetooth pairing, audio quality, and suspend/resume behavior still need more
  coverage.
