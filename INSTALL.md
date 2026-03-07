# Installation Guide

This repository installs the Linux-side MT7927 fixes from its own vendored
source tree. A fresh Ubuntu machine does not need any earlier local driver
attempt.

The only external input still required is firmware. This repo extracts the
needed MT6639 blobs from a vendor Windows package, but it does not redistribute
them.

## Requirements

- Ubuntu `24.04`
- kernel `6.14.x`
- Secure Boot disabled, or custom module signing handled separately
- temporary internet access for `apt` if build dependencies are missing
- a vendor Windows package containing `mtkwlan.dat` and, for Bluetooth,
  `mtkbt.dat` or equivalent data blobs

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

One-step Wi-Fi install:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

The installer:

- installs missing build dependencies
- installs the required Wi-Fi firmware if it is missing
- copies the vendored source tree into `/usr/src/mediatek-mt7927-2.4`
- builds and installs the DKMS package
- overlays the resulting modules into `/lib/modules/<kernel>/updates/mt76`
- refreshes `depmod` and `initramfs`
- reloads `mt7925e`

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
nmcli device wifi list --rescan yes
journalctl -k -b | grep -E 'MT7927 raw CHIPID|WM Firmware Version|renamed from wlan0'
./scripts/validate_wifi_path.sh wlo1
```

Expected signs:

- a Wi-Fi interface such as `wlo1`
- nearby access points in `nmcli device wifi list`
- traffic validation succeeds over `wlo1`

Example connection:

```bash
nmcli device wifi connect "<ssid>" password "<password>" ifname wlo1
```

If association works but traffic is unreliable:

```bash
nmcli connection modify "<ssid>" connection.auth-retries 3
nmcli connection modify "<ssid>" 802-11-wireless.powersave 2
nmcli connection down "<ssid>"
nmcli connection up "<ssid>"
```

If Ethernet is active on the same LAN, it can mask Wi-Fi validation. Disconnect
Ethernet while testing or bind test traffic explicitly to `wlo1`.

## Install Bluetooth

One-step Bluetooth install:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

The installer:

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

## Verify Bluetooth

```bash
hciconfig -a
bluetoothctl show
bluetoothctl --timeout 10 scan on
```

Expected signs:

- `hci0` is `UP RUNNING`
- a real Bluetooth address is present
- `bluetoothctl show` reports a default controller
- nearby devices appear during scanning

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
- Some ICMP loss may still exist even when Wi-Fi is otherwise usable.
- Bluetooth is validated for controller bring-up and discovery.
- Bluetooth pairing, audio quality, and long suspend/resume behavior still need
  broader testing.
