# MT7927 Wi-Fi Fix For Ubuntu 24.04

This repository packages the working Linux-side Wi-Fi fix we used for the
MediaTek MT7927 / MT6639 module on Ubuntu `24.04` with kernel `6.14.x`.
It installs a patched local `mt76` / `mt7925e` source tree and extracts the
required MT6639 Wi-Fi firmware from a vendor Windows package.

Important: the Windows package is used only as a firmware source. This repo
does not run or port the Windows driver.

## Current State

Validated on the original test machine:

- Ubuntu `24.04`
- kernel `6.14.0-37-generic`
- Wi-Fi PCI device `14c3:7927`
- interface created as `wlo1`
- WPA2 association
- DHCP lease
- DNS resolution
- HTTP traffic bound to `wlo1`

Current low-latency defaults in this repo:

- PCIe ASPM is disabled for MT7927
- MT7927 runtime PM is disabled by default
- MT7927 deep sleep is disabled by default
- NetworkManager Wi-Fi powersave is disabled globally

On the validated machine, disabling MT7927 runtime PM and deep sleep reduced
gateway RTT from roughly `4.9 ms avg / 16.8 ms max` to roughly
`1.7 ms avg / 4.2 ms max` during the same session.

Still not broadly validated:

- kernels outside Ubuntu `24.04` / `6.14.x`
- long-duration soak testing across multiple access points
- suspend/resume behavior

## Install

```bash
sudo FIRMWARE_SOURCE=/path/to/vendor-windows-package ./scripts/setup_mt7927_ubuntu_fix.sh
```

## Verify

```bash
nmcli device status
iw dev wlo1 link
sudo ./scripts/validate_wifi_path.sh wlo1
```

Healthy signs:

- `wlo1` stays associated and carries real HTTP traffic
- `iw dev wlo1 get power_save` reports `off`
- `sudo ./scripts/validate_wifi_path.sh` shows `runtime-pm=0` and `deep-sleep=0`
- gateway RTT stays low and stable while browsing

## Useful Context

- If Ethernet is active on the same LAN, disconnect it while validating Wi-Fi.
- Wi-Fi is installed through DKMS, so it should persist across normal reboots
  and future kernel updates for this package.
- The separate Bluetooth fix is expected to persist across normal reboots on
  the current kernel, but its modules are installed per-kernel and may need the
  Bluetooth setup script to be rerun after a kernel upgrade.
- If `iw reg get` still shows `country 00`, fix the regulatory country on the
  AP/client side before final performance tuning.
- If association is still flaky on a saved connection, try:

```bash
nmcli connection modify "<ssid>" connection.auth-retries 3
nmcli connection down "<ssid>"
nmcli connection up "<ssid>"
```

## Rollback

```bash
sudo ./scripts/rollback_mt7927_ubuntu_fix.sh
```
