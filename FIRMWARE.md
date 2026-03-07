# Firmware Guide

This repo uses Linux drivers. It does not use the Windows driver itself.

The only reason a vendor Windows package is needed is that it contains the
firmware blobs required by the MT7927 / MT6639 hardware, and those blobs are
not redistributed here.

## Accepted Inputs

The firmware helper scripts accept:

- a vendor Windows driver archive
- a raw `mtkwlan.dat`
- a raw `mtkbt.dat`
- an extracted driver directory containing those files

Typical package contents include files such as:

- `mtkwecx.inf`
- `mtkwecx.sys`
- `mtkwlan.dat`
- `mtkbt.dat`

## Wi-Fi Firmware

Required Wi-Fi blobs:

- `WIFI_MT6639_PATCH_MCU_2_1_hdr.bin`
- `WIFI_RAM_CODE_MT6639_2_1.bin`

Install them with:

```bash
./scripts/install_mt7927_firmware.sh /path/to/vendor-windows-package
```

Installed locations:

- `/lib/firmware/mediatek/mt7927/`
- `/lib/firmware/mediatek/mt7925/`

The `mt7925` copy is a compatibility copy for backports that still reference
that path.

## Bluetooth Firmware

Required Bluetooth blob:

- `BT_RAM_CODE_MT6639_2_1_hdr.bin`

Install it with:

```bash
./scripts/install_mt7927_bluetooth_firmware.sh /path/to/vendor-windows-package
```

Installed location:

- `/lib/firmware/mediatek/mt6639/`

## One-Step Install

The main setup scripts can install firmware automatically if you pass
`FIRMWARE_SOURCE`:

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_bluetooth_fix.sh
```

If you want both, run the Wi-Fi setup first and the Bluetooth setup second.

## Verify

```bash
find /lib/firmware -maxdepth 3 \
  \( -iname 'WIFI_MT6639_PATCH_MCU_2_1_hdr.bin' -o -iname 'WIFI_RAM_CODE_MT6639_2_1.bin' -o -iname 'BT_RAM_CODE_MT6639_2_1_hdr.bin' \) \
  | sort
```

## Helper Scripts

- `scripts/extract_mt7927_firmware.py`
- `scripts/install_mt7927_firmware.sh`
- `scripts/extract_mt7927_bluetooth_firmware.py`
- `scripts/install_mt7927_bluetooth_firmware.sh`
