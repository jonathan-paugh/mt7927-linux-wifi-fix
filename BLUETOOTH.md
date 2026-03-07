# Bluetooth Exploration

This branch contains an experimental Bluetooth fix for the MT7927 / MT6639
combo module on Ubuntu `24.04` with kernel `6.14.x`.

It is intentionally separate from `main`, which remains the validated Wi-Fi-only
path.

## What Failed On Stock Ubuntu

On the tested machine:

- the USB Bluetooth device enumerated as `0489:e0fa`
- `btusb` and `btmtk` loaded
- `hci0` existed, but stayed down with:
  - all-zero BD_ADDR
  - no default controller in `bluetoothctl`
  - kernel log error `Bluetooth: hci0: Opcode 0x0c03 failed: -16`

## Working Fix On This Branch

The working path was:

1. install the MT6639 Bluetooth firmware blob
2. use the vendored newer `btmtk`
3. use the vendored newer `btusb`
4. apply one Ubuntu `6.14` compatibility shim to `btusb.c` for missing
   `hci_drv.h`

With that pair installed, the controller came up correctly with:

- a real public Bluetooth address
- `UP RUNNING` in `hciconfig`
- a default controller in `bluetoothctl`
- successful device discovery during `bluetoothctl scan on`

## Install Firmware

If the Bluetooth firmware is not already present:

```bash
./scripts/install_mt7927_bluetooth_firmware.sh /path/to/windows-driver-package
```

This installs:

- `/lib/firmware/mediatek/mt6639/BT_RAM_CODE_MT6639_2_1_hdr.bin`

## Install Bluetooth Fix

```bash
sudo FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

If the firmware is already installed:

```bash
sudo ./scripts/setup_mt7927_bluetooth_fix.sh
```

## Rollback

```bash
sudo ./scripts/rollback_mt7927_bluetooth_fix.sh
```

## Current Scope

- This branch is experimental.
- The validation so far is controller bring-up and discovery, not long-term
  pairing/audio stability.
- `main` should still be treated as the stable Wi-Fi-focused path until this
  Bluetooth work is cleaned up and merged deliberately.
