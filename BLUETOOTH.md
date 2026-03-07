# Bluetooth Guide

This repository includes a working Bluetooth fix for the MT7927 / MT6639 combo
module on Ubuntu `24.04` with kernel `6.14.x`.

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

## Rollback

```bash
sudo ./scripts/rollback_mt7927_bluetooth_fix.sh
```

## Current Confidence

Validated so far:

- controller bring-up from a stock-broken baseline
- repeated discovery scans
- rollback back to stock
- successful re-application after rollback

Not yet fully validated:

- pairing with multiple real devices
- audio streaming stability
- suspend/resume behavior
