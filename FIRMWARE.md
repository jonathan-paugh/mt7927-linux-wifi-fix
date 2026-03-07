# Firmware Guide

The patched driver in this repository requires two Wi-Fi firmware blobs for the
MT7927 / MT6639 device family:

- `WIFI_MT6639_PATCH_MCU_2_1_hdr.bin`
- `WIFI_RAM_CODE_MT6639_2_1.bin`

These blobs are not redistributed in this repository. Instead, extract them from
a user-supplied Windows MT7927 driver package.

## Accepted Inputs

The firmware installer accepts any of these:

- a Windows driver archive that contains `mtkwlan.dat`
- a raw `mtkwlan.dat` file
- an extracted Windows driver directory that contains `mtkwlan.dat`

Typical package contents look like:

- `mtkwecx.inf`
- `mtkwecx.sys`
- `mtkwlan.dat`

## Install Firmware

From the repo root:

```bash
./scripts/install_mt7927_firmware.sh /path/to/windows-driver-package
```

Or point it directly at `mtkwlan.dat`:

```bash
./scripts/install_mt7927_firmware.sh /path/to/mtkwlan.dat
```

The script extracts the required Wi-Fi blobs and installs them into:

- `/lib/firmware/mediatek/mt7927/`
- `/lib/firmware/mediatek/mt7925/`

The second location is a compatibility copy for older MT7927 backports that
still referenced the `mt7925` firmware path.

## One-Step Install

You can also let the main installer do this automatically:

```bash
sudo FIRMWARE_SOURCE=/path/to/windows-driver-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

## Verify

After installation, confirm the files exist:

```bash
find /lib/firmware -maxdepth 3 \
  \( -iname 'WIFI_MT6639_PATCH_MCU_2_1_hdr.bin' -o -iname 'WIFI_RAM_CODE_MT6639_2_1.bin' \) \
  | sort
```

## Notes

- This repo only handles the Wi-Fi firmware path needed for the validated fix.
- Bluetooth firmware for MT6639 is separate and is not installed by this flow.
- The extraction helper is [scripts/extract_mt7927_firmware.py](scripts/extract_mt7927_firmware.py).
