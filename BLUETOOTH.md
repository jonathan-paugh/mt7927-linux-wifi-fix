# Bluetooth Guide

This repository includes a working Bluetooth fix for the MT7927 / MT6639 combo
module on Ubuntu `24.04` with kernel `6.14.x`.

## Current State

Validated on the original test machine:

- USB device present as `0489:e0fa`
- `hci0` comes up with a non-zero public address
- `bluetoothctl show` reports a default controller
- repeated discovery scans work
- rollback back to stock works
- re-applying the fix after rollback also works

Not yet fully validated:

- pairing with multiple real devices
- audio streaming stability
- suspend/resume behavior

## What Failed On Stock Ubuntu

On the validated system, stock Ubuntu Bluetooth showed all of these:

- USB device present as `0489:e0fa`
- `btusb` and `btmtk` loaded
- `hci0` existed but stayed down
- all-zero Bluetooth address
- `bluetoothctl show` reported no default controller
- kernel log error `Bluetooth: hci0: Opcode 0x0c03 failed: -16`

## What This Repo Changes

The Bluetooth path in this repo does three things:

- installs the required MT6639 Bluetooth firmware blob
- builds and overlays the vendored `btmtk`
- builds and overlays the vendored `btusb`

The vendored `btusb.c` also carries a small Ubuntu `6.14` compatibility shim so
the modules build cleanly against the tested kernel headers.

## Install

If firmware is not already present:

```bash
./scripts/install_mt7927_bluetooth_firmware.sh /path/to/vendor-windows-package
```

Then install the Bluetooth fix:

```bash
sudo ./scripts/setup_mt7927_bluetooth_fix.sh
```

Or do it in one step:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

Supported installer options:

```bash
sudo KVER=<kernel-version> FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
sudo SOURCE_TREE=/path/to/bluetooth-source FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

## Verify

```bash
hciconfig -a
bluetoothctl show
bluetoothctl --timeout 10 scan on
```

Good signs:

- `hci0` is `UP RUNNING`
- `BD Address` is non-zero
- `bluetoothctl show` reports a default controller
- nearby devices appear during scanning

## Persistence

- The Bluetooth fix should survive normal reboots on the current kernel.
- The Bluetooth modules are installed per-kernel rather than through DKMS.
- After a kernel upgrade, rerun `./scripts/setup_mt7927_bluetooth_fix.sh` for
  the new kernel.

## Rollback

```bash
sudo ./scripts/rollback_mt7927_bluetooth_fix.sh
```
