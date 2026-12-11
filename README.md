![bootm8 logo](logo/bootm8.png)
# bootm8

A tethered boot & SSH ramdisk tool for the **iPhone 6 (A8)**, built on the [checkm8](https://github.com/axi0mX/ipwndfu) bootrom exploit. Puts the device into DFU mode, sends a custom boot chain over USB, and optionally drops you into a root SSH shell on a ramdisk.

> The name's a triple pun: check**m8** (the exploit), boot-**m8** ("mate"), and the **A8** chip inside the iPhone 6.

This is the iPhone 6 / A8 reference implementation. checkm8 covers chips **A5 through A11**, so this repo is meant to be forked for other devices — see [Porting to other devices](#porting-to-other-devices) below.

## What it does

1. Parses CLI flags for boot mode, SSH mode, custom boot-args, ports, etc.
2. Re-execs itself with `sudo` if not already root (required for raw USB access).
3. Downloads required binaries (`irecovery`, `gaster`, `iproxy`, `sshpass`) from a `bins/` folder, cloning them from GitHub if missing.
4. Verifies the required `.img4` boot files are present (`iBSS`, `iBEC`, `devicetree`, `kernelcache`, and `ramdisk` for SSH mode).
5. Waits for the device to appear in DFU mode (with an optional guided button-sequence helper).
6. Runs the checkm8 exploit via `gaster pwn` (and `gaster reset`) to gain code execution in the bootrom.
7. Sends the boot chain over USB in order (iBSS → iBEC → devicetree → ramdisk/trustcache → kernelcache) and boots it.
8. If `-ssh` is passed, proxies a local port to the device over USB (`iproxy`) and SSHes into the booted ramdisk as root.

## Requirements

- **macOS** (uses `xattr` to clear quarantine flags on downloaded binaries; untested on Linux/Windows)
- An iPhone 6, USB cable, and a working USB port
- `git`, `bash`, `ssh` (standard on macOS)
- The following binaries in a `bins/` folder next to the script (auto-downloaded on first run if missing):
  - [`irecovery`](https://github.com/libimobiledevice/libirecovery) — talk to the device in DFU/recovery mode
  - [`gaster`](https://github.com/0x7ff/gaster) — checkm8 exploit + bootrom patching
  - [`iproxy`](https://github.com/libimobiledevice/libusbmuxd) — USB port forwarding for SSH
  - `sshpass` (optional) — non-interactive SSH password auth
- Boot files in a `boot/` folder: `iBSS.img4`, `iBEC.img4`, `devicetree.img4`, `kernelcache.img4`, and `ramdisk.img4` + `trustcache.img4` for SSH mode. **These are not included** — you must build/sign them yourself (e.g. with `img4tool` + your own SHSH/APTicket or a signed ramdisk for your iOS version).

## Usage

```bash
./bootm8 [options]
```

| Flag | Description |
|---|---|
| `-ssh` | Boot ramdisk and connect via SSH |
| `-c` | Mirror the SSH shell to the device screen (requires `-ssh`, forces `-v`) |
| `-m`, `--mount` | Auto-run `mount_filesystems` on SSH connect |
| `--boot-args <args>` | Set custom boot-args |
| `-v` | Enable verbose boot (`-v`) |
| `--dfu` | Run an interactive DFU countdown helper only |
| `-r`, `--recovery` | Exit recovery mode and reboot normally |
| `-p`, `--port <port>` | Local SSH port (default: `2222`) |
| `-d`, `--device-port <port>` | Device SSH port (default: `22`) |
| `-w`, `--wait <sec>` | Seconds to wait for ramdisk boot (default: `8`) |
| `-b`, `--boot-dir <dir>` | Custom boot files folder |
| `--bins <dir>` | Custom binaries folder |
| `--pass <password>` | SSH password (default: `alpine`) |
| `--repo <user/repo>` | Custom GitHub repo for bins |
| `--no-pwn` | Skip the gaster pwn step |
| `--no-reset` | Skip the gaster reset step |
| `-y`, `--yes` | Skip prompts while waiting for DFU |
| `-h`, `--help` | Show help |

### Examples

```bash
# Guided DFU-mode helper only, no boot
./bootm8 --dfu

# Tethered boot, verbose
./bootm8 -v

# Tethered boot into SSH ramdisk, auto-mount filesystems
./bootm8 -ssh -m
```

## Porting to other devices

checkm8 works on **A5–A11** chips. To add support for another device:

1. Fork this repo and rename it `bootm8-<device>` (e.g. `bootm8-ip7`, `bootm8-a10`).
2. Swap in boot files (`iBSS`, `iBEC`, `devicetree`, `kernelcache`) built/signed for the target device and iOS version.
3. Update the `dfu_helper()` text — button combos for entering DFU differ (e.g. iPhone 7+ uses Volume Down + Side Button instead of Home).
4. Confirm `gaster` and `irecovery` support your target chip (gaster's exploit path differs slightly across A5/A7–A11 generations).
5. Update this README's requirements table for your device.

Naming convention for forks: either by device (`bootm8-ip7`) or by chip (`bootm8-a10`) — chip-based naming is more precise since several devices can share a SoC.

## Credits

- [gaster](https://github.com/0x7ff/gaster) by 0x7ff — checkm8 exploit implementation
- [libirecovery](https://github.com/libimobiledevice/libirecovery) / [libusbmuxd](https://github.com/libimobiledevice/libusbmuxd) — libimobiledevice project
- [checkm8](https://github.com/axi0mX/ipwndfu) by axi0mX — original bootrom exploit
- [kometa](https://github.com/Zer0xDev/Kometa) Kometa by Zer0xDev — source for precompiled irecovery/gaster/iproxy binaries

## Disclaimer

This tool interacts with device bootrom-level exploits. Use only on devices you own. The maintainers are not responsible for bricked devices or data loss. This project is not affiliated with or endorsed by Apple Inc.

## License

See [LICENSE](LICENSE). *(Pick one — MIT or GPL-3.0 are common choices for jailbreak tooling.)*
