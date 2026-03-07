# MT7927 Wi-Fi And Bluetooth Fix For Ubuntu 24.04

This repository packages the Linux-side fixes we used to make the MediaTek
MT7927 / MT6639 combo module usable on Ubuntu `24.04` with kernel `6.14.x`.

It includes:

- patched Wi-Fi driver source for `mt76` / `mt7925e`
- patched Bluetooth modules for `btusb` / `btmtk`
- installer, rollback, and validation scripts
- firmware extraction helpers that pull the required MT6639 blobs from a vendor
  Windows package

Important: the Windows package is used only as a firmware source. This repo
does not run or port the Windows driver.

## Current State

Validated on the original test machine:

- Ubuntu `24.04`
- kernel `6.14.0-37-generic`
- Wi-Fi PCI device `14c3:7927`
- Bluetooth USB device `0489:e0fa`

Validated Wi-Fi behavior:

- interface created as `wlo1`
- WPA2 association
- DHCP lease
- DNS resolution
- interface-bound HTTP traffic

Current Wi-Fi defaults in this repo:

- PCIe ASPM disabled for MT7927
- MT7927 runtime PM disabled by default
- MT7927 deep sleep disabled by default
- NetworkManager Wi-Fi powersave disabled globally

Validated Bluetooth behavior:

- `hci0` comes up with a real public address
- `bluetoothctl show` reports a default controller
- repeated discovery scans work
- rollback and re-setup both work

Still not broadly validated:

- Wi-Fi across more access points, more kernels, and suspend/resume
- Bluetooth pairing/audio stability with more real devices

## Install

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
iw dev wlo1 link
sudo ./scripts/validate_wifi_path.sh wlo1
```

Healthy Wi-Fi signs:

- `wlo1` stays associated and carries real traffic
- `iw dev wlo1 get power_save` reports `off`
- `sudo ./scripts/validate_wifi_path.sh` shows `runtime-pm=0` and
  `deep-sleep=0`

Bluetooth:

```bash
hciconfig -a
bluetoothctl show
bluetoothctl --timeout 10 scan on
```

Healthy Bluetooth signs:

- `hci0` is `UP RUNNING`
- `BD Address` is non-zero
- nearby devices appear during scanning

## Persistence

- Wi-Fi is installed through DKMS, so it should survive normal reboots and be
  rebuilt for future kernel updates.
- The Bluetooth fix survives normal reboots on the current kernel, but it is
  installed per-kernel rather than through DKMS. After a kernel upgrade, rerun
  the Bluetooth setup script for the new kernel.

## Useful Context

- If Ethernet is active on the same LAN, disconnect it while validating Wi-Fi.
- If `iw reg get` still shows `country 00`, fix the regulatory country on the
  AP/client side before final Wi-Fi tuning.
- If a saved Wi-Fi connection is still flaky, try:

```bash
nmcli connection modify "<ssid>" connection.auth-retries 3
nmcli connection down "<ssid>"
nmcli connection up "<ssid>"
```

## More Detail

- `INSTALL.md`: full Wi-Fi and Bluetooth install, verify, rollback, persistence
- `FIRMWARE.md`: Wi-Fi and Bluetooth firmware inputs, install, and locations
- `BLUETOOTH.md`: Bluetooth-specific behavior, troubleshooting, and current
  confidence
