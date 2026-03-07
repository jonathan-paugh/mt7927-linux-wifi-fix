# MT7927 Linux Wi-Fi And Bluetooth Fix For Ubuntu 24.04

This repository packages the working Linux-side fix we used for the MediaTek
MT7927 / MT6639 combo module on Ubuntu `24.04` with kernel `6.14.x`.

What is in this repo:

- patched Linux Wi-Fi driver source for `mt76` / `mt7925e`
- patched Linux Bluetooth modules for `btusb` / `btmtk`
- installer, rollback, and validation scripts
- firmware extraction helpers that pull the required MT6639 blobs from a vendor
  Windows package

Important: the Windows package is only used as a firmware source. This repo does
not run or port the Windows driver.

## Validated State

Validated on the original test machine:

- Ubuntu `24.04`
- kernel `6.14.0-37-generic`
- Wi-Fi device `14c3:7927`
- Bluetooth USB device `0489:e0fa`

Validated Wi-Fi behavior:

- interface created as `wlo1`
- WPA2 association
- DHCP lease
- DNS resolution
- HTTP traffic bound to `wlo1`

Validated Bluetooth behavior:

- `hci0` comes up with a real public address
- `bluetoothctl show` reports a default controller
- repeated `bluetoothctl scan on` discovery works
- setup, rollback, and re-setup all work from the command-line scripts

Not yet fully validated:

- long-term Bluetooth pairing stability
- Bluetooth audio quality and resume behavior
- kernels outside Ubuntu `24.04` / `6.14.x`

## Quick Start

Wi-Fi:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

Bluetooth:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

If you want both, run the Wi-Fi installer first and the Bluetooth installer
second.

## Verify

Wi-Fi:

```bash
nmcli device status
nmcli device wifi list --rescan yes
./scripts/validate_wifi_path.sh wlo1
```

Bluetooth:

```bash
hciconfig -a
bluetoothctl show
bluetoothctl --timeout 10 scan on
```

## Repository Layout

- `INSTALL.md`: end-to-end install and rollback flow
- `FIRMWARE.md`: how firmware extraction works and which blobs are required
- `BLUETOOTH.md`: Bluetooth-specific behavior, verification, and limits
- `vendor/mediatek-mt7927-2.4`: vendored patched Linux source tree
- `scripts/setup_mt7927_ubuntu_fix.sh`: Wi-Fi install
- `scripts/rollback_mt7927_ubuntu_fix.sh`: Wi-Fi rollback
- `scripts/setup_mt7927_bluetooth_fix.sh`: Bluetooth install
- `scripts/rollback_mt7927_bluetooth_fix.sh`: Bluetooth rollback
- `scripts/validate_wifi_path.sh`: confirms traffic is really leaving over Wi-Fi

## Why This Repo Exists

Stock Ubuntu on the validated system had related MediaTek drivers, but not
working support for this exact MT7927 combination. Wi-Fi either failed during
firmware bring-up or never exposed a usable interface, and stock Bluetooth left
`hci0` in a broken zero-address state.

This repo replaces those non-working paths with a newer Linux source base plus
the Ubuntu `6.14` compatibility changes needed to build and load correctly.

## Wi-Fi Notes

If Wi-Fi associates but traffic still looks broken:

- verify the path with `./scripts/validate_wifi_path.sh wlo1`
- disconnect Ethernet while testing if both interfaces are on the same LAN
- if association is flaky, try:

```bash
nmcli connection modify "<ssid>" connection.auth-retries 3
nmcli connection modify "<ssid>" 802-11-wireless.powersave 2
```

## Rollback

Wi-Fi:

```bash
sudo ./scripts/rollback_mt7927_ubuntu_fix.sh
```

Bluetooth:

```bash
sudo ./scripts/rollback_mt7927_bluetooth_fix.sh
```

## Sources

- `jetm/mediatek-mt7927-dkms`
- `openwrt/mt76` issue `#927`
- `openwrt/mt76` issue `#1061`
