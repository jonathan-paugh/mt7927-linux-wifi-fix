# Vendored Driver Source

The `mediatek-mt7927-2.4` tree in this directory is the patched Linux source
snapshot used by this repository.

It provides:

- the Wi-Fi modules installed by `scripts/setup_mt7927_ubuntu_fix.sh`
- the Bluetooth modules installed by `scripts/setup_mt7927_bluetooth_fix.sh`

It is derived from `jetm/mediatek-mt7927-dkms`, with the Ubuntu `6.14`
compatibility changes already applied so the repo can build directly from the
local tree without fetching or patching anything at install time.

The reference Wi-Fi compatibility diff is kept in:

`patches/ubuntu-6.14-mt7927-wifi-only.patch`
