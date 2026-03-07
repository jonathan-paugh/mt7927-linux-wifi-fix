# Vendored Driver Source

The `mediatek-mt7927-2.4` tree in this directory is the patched MT7927 Wi-Fi
driver source snapshot used by this repository's installer.

It is derived from `jetm/mediatek-mt7927-dkms`, with the Ubuntu `6.14`
compatibility changes already applied so the installer can build directly from
the local tree without fetching or patching an upstream source checkout.

This is intentional: the repository is meant to be self-contained for fresh
installs and must not depend on any earlier local `wifi_module` experiment from
the original development machine.

The reference diff for the local Ubuntu `6.14` compatibility layer is kept in:

`patches/ubuntu-6.14-mt7927-wifi-only.patch`
