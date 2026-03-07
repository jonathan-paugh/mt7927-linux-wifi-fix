# Driver History

This repository was not the first MT7927 attempt on the machine where the fix
was developed.

## What Existed Before

An earlier local project existed in a separate `wifi_module` working directory on
the original development machine.

That project had already done meaningful work:

- patched `mt76/mt7925e` to bind to `14c3:7927`
- added MT6639-related firmware handling
- installed custom modules into `/lib/modules/<kernel>/updates/mt76`
- captured diagnostics and failure logs

## Why The Earlier Attempt Still Failed

The older stack still stalled during firmware bring-up.

The observed failure mode was:

- `mt7925e` bound to the device
- hardware registers were reachable
- firmware download started
- `PATCH_SEM_CONTROL` timed out
- the kernel logged `Failed to get patch semaphore`
- initialization aborted before a usable Wi-Fi interface appeared

That failure is documented in the earlier project's `STATUS.md` and
`diag/install-last.log`.

## What This Repo Changes Relative To That Attempt

This repository replaces the earlier non-working backport with a newer MT7927
driver base from `jetm/mediatek-mt7927-dkms`, then adds the Ubuntu `6.14`
compatibility layer needed to build and install it cleanly on Ubuntu `24.04`.

Unlike the earlier documentation version of this repo, the repository is now
self-contained: it vendors the patched driver source snapshot directly under
`vendor/mediatek-mt7927-2.4`, and the installer builds from that local tree.

The fix also handles Ubuntu's module precedence correctly by placing the working
modules in `/lib/modules/<kernel>/updates/mt76`, which is where the system was
already preferring to load custom copies from.

## Stock Ubuntu Versus The Earlier Attempt Versus This Repo

Stock Ubuntu in-tree module:

- `mt7925e` present
- aliases for `14c3:0717` and `14c3:7925`
- no `14c3:7927` alias

Earlier local `wifi_module` attempt:

- added `14c3:7927` binding
- added MT6639 firmware references
- still failed during firmware initialization

Current repository:

- uses a newer MT7927-capable upstream base
- applies Ubuntu `6.14` compatibility fixes
- installs a working replacement into the preferred module path
- validated with real Wi-Fi association and traffic on `wlo1`
