<p align="center"><img src="1798329501452.png" width="600" alt="lo1down"></p>

# lo1down only using root!

Automated **Android (Termux)** port and CLI wrapper for [downr1n](https://github.com/edwin170/downr1n) — tether-downgrade checkm8 iOS devices (A9–A11) **without a PC**.

> **Status: v2.3.9 (Beta)**
> The full automated pipeline on rooted Android (Termux `aarch64`) is implemented: `DFU → PWND → SSH Ramdisk (auto AMFI patch verification) → local iBSS/iBEC handoff → Recovery replug prompt → futurerestore --no-ibss`.
>
> **Known open issue:** Tested on iPhone 7 Plus (GSM) (`iPhone9,4`, `d111ap`) targeting **iOS 13.4.1** and **iOS 13.7** with **iOS 15.8.8 SEP** — `iBoot-5540` loads `ramdisk` and `device tree`, displays the green screen and Apple logo, then stops at `62039c63193986a:372` (`lib/sepfw/sepfirmware.c`). Reports from other devices and iOS 14.x are welcome!

## Features

- **Zero-PC workflow** — runs directly on a rooted Android device via Termux + `tsu` (`aarch64`).
- **One-command interactive menu & CLI** — run `./lo1down` instead of juggling manual scripts.
- **Direct-run guard** — `downr1n.sh` refuses to run outside `./lo1down` (`LO1DOWN_ACTIVE=1`), preventing broken Termux environments.
- **Automatic Termux fixes**:
  - Forces Termux-safe `TMPDIR` (`/data/data/com.termux/files/usr/tmp`) instead of `tsu`'s `.suroot/.tmp`.
  - Cleans up stale `usbmuxd` and `iproxy` wrapper shells automatically.
  - Auto-patches and **verifies** the SSH ramdisk AMFI kernel patch using the ramdisk's **own** `IM4M` (with safe `--lzss` fallback).
  - Reuses prepared `work/` + `blobs/` files on repeat runs (skips the SSH ramdisk step when `BuildManifest.plist` matches the target version).
  - **Dead `api.m1sta.xyz` bypass** — sends locally prepared `iBSS.img4` / `iBEC.img4` from `work/` and launches `futurerestore` with `--no-ibss`.
  - Handles Android USB hub re-enumeration quirks with an automatic replug prompt for `05ac:1281`.
  - Keeps `ramdisk/shsh/` intact (required by `sshrd.sh`).

## Requirements

- Rooted Android device (`aarch64`) with **Termux** and `tsu`.
- USB OTG adapter / powered USB hub + Lightning cable.
- Checkm8-compatible iOS device (**A9–A11**).
  - **A10 & A11:** passcode must be disabled before downgrading.
- Target `.ipsw` file placed in `ipsw/`.
- Termux packages: `git`, `curl`, `wget`, `zip`, `unzip`, `python`, `libimobiledevice`, `usbmuxd`, `xz-utils`.

> **Important:** Do **not** delete `ramdisk/shsh/` — it contains generic template files from `SSHRD_Script` needed to build the SSH ramdisk (not personal device blobs).

## Usage

Place your target `.ipsw` inside `ipsw/`, connect your iPhone in DFU mode, and run inside `tsu`:

```bash
cd /data/data/com.termux/files/home/downr1n-android
chmod +x lo1down run.sh

# Interactive menu
./lo1down

# Direct downgrade command
./lo1down downgrade 13.7 ipsw/iPhone_5.5_P3_13.7_17H35_Restore.ipsw
```

### Commands

| Command | Description |
| --- | --- |
| `./lo1down` | Open the interactive menu |
| `./lo1down dg <ver> <ipsw>` | Full automated downgrade pipeline (skips SSH ramdisk if `work/` already matches `<ver>`) |
| `./lo1down dg <ver> <ipsw> --rebuild` | Force rebuilding `work/` from scratch |
| `./lo1down rs <ver> <ipsw>` | Run `futurerestore` step using existing `work/` files |
| `./lo1down rd [ver]` | Build SSH ramdisk (default: `15.6`) |
| `./lo1down ssh` | Connect to a booted SSH ramdisk (`localhost:2222`) |
| `./lo1down reset` | Clear temporary `work/`, `boot/`, `logs/`, and `ramdisk/boot/` (keeps `ipsw/` and `blobs/`) |

## Android / Termux Notes

- **USB replug after entering Recovery:** On some Android xHCI controllers / USB hubs, the phone stays invisible after `iBSS`/`iBEC` handoff until you unplug and replug the cable. `lo1down` detects this and pauses automatically until `05ac:1281` appears.
- **`api.m1sta.xyz` is unreachable:** `libipatcher` fails with `error 18350095 (failed to get FirmwareJson from Server)` if `futurerestore` runs from DFU mode. `lo1down` avoids this by booting local `work/iBSS.img4` and `work/iBEC.img4` into Recovery first, then running `futurerestore --no-ibss`.
- **`tsu` and `~`:** Under `tsu`, `~` points to `.suroot/`. Always use full paths (`/data/data/com.termux/files/home/downr1n-android/...`) when downloading or moving `.ipsw` files.

## Important Caveats

- **A8/A8X** devices are not recommended with `downr1n` — use [dualra1n](https://github.com/dualra1n/dualra1n) instead.
- **iPhone X on iOS 16** cannot be downgraded with this method.
- **iOS 13 on Touch ID devices** (e.g., iPhone 7 / 7 Plus): Touch ID and the capacitive Home button may not work.
- **A11** devices cannot downgrade to iOS 14.2 or lower.
- If you are stuck in Recovery mode, run:

```bash
futurerestore --exit-recovery
# or
irecovery -n
```

## Warning

I am **not** responsible for data loss or device damage. Always back up your data (and activation files if coming from iOS 16) before attempting any downgrade.

## Credits

This project is an Android/Termux wrapper and port built on the work of the community:

- [edwin170/downr1n](https://github.com/edwin170/downr1n) — original downgrade script (Apache-2.0)
- [verygenericname/SSHRD_Script](https://github.com/verygenericname/SSHRD_Script) — SSH ramdisk creation
- [0x7ff/gaster](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2F0x7ff%2Fgaster) — checkm8 DFU utility
- [futurerestore](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2Ffuturerestore%2Ffuturerestore) — restore engine
- [m1sta/pyimg4](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2Fm1stadev%2Fpyimg4), [tihmstar](https://github.com/tihmstar) (`img4tool`, `pzb`, `iBoot64Patcher`, `liboffsetfinder64`), [xerub](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2Fxerub) (`img4lib`), [Ralp0045](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2FRalph0045) (`Kernel64Patcher`, `dtree_patcher`), `libimobiledevice` / `nikias`, `iSuns9`, `Nathan`, `uckermark`, `sasa`, and `mineek`.

Port & automation by **appleinternals** (`Lodas/appleinternals`).
