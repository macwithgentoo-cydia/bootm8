# Contributing to bootm8-ip6

Thanks for your interest in contributing! This repo is both the **source code** and the iPhone 6 / A8 reference implementation of `bootm8`. It has only been tested on the iPhone 6 — this specific implementation (boot files, DFU button sequence, binaries) targets that device, so other checkm8-supported chips (A5–A11) are untested here and will need their own fork. Here's how to help.

## Ways to contribute

- **Bug fixes** for the existing iPhone 6 / A8 flow (DFU detection, boot sequencing, SSH handling, etc.)
- **New device forks** — porting `bootm8` to other checkm8-exploitable chips (A5–A11)
- **Documentation** improvements
- **Cross-platform support** (e.g. Linux) — currently macOS-only due to the `xattr` quarantine-clearing step and `sudo`/USB assumptions

## Forking for a new device

If you're adding support for a device other than the iPhone 6:

1. **Don't PR device-specific changes into this repo.** This repo is scoped to the iPhone 6 / A8 only. Instead, fork it into a new repo named `bootm8-<device>` or `bootm8-<chip>` (e.g. `bootm8-ip7`, `bootm8-a10`).
2. Update the following for your target device:
   - `dfu_helper()` — the button combo for entering DFU mode differs across devices (Home button vs. Volume Down + Side Button on newer models).
   - Required `.img4` boot files — confirm your devicetree/kernelcache/ramdisk are built and signed for the correct device identifier and iOS version.
   - The README's requirements table and usage examples.
3. Confirm `gaster` supports your target chip — the checkm8 exploit path varies slightly between chip generations (A5/A7 vs A8–A11).
4. Once your fork is working, open a PR against the main `bootm8` organization README (if one exists) to link to it, so people can discover device-specific forks easily.

## Submitting changes

1. Fork the repo and create a branch (`git checkout -b fix/dfu-timeout`).
2. Keep changes focused — one fix or feature per PR.
3. Test on real hardware before submitting. This tool talks directly to a device bootrom; untested changes can be hard to debug from a PR alone.
4. Describe in your PR:
   - What you changed and why
   - What device/iOS version you tested on
   - Any new requirements (binaries, permissions, etc.)

## Code style

- Keep it POSIX-friendly bash where possible; the script currently targets `bash` with `set -Eeuo pipefail`.
- Match the existing flag-parsing style (`case` statement, `shift`/`shift 2`) for new options.
- Keep error messages short and prefixed with `bootm8:` or `error:` to match existing output.

## Reporting issues

When filing an issue, please include:
- Device model and iOS/bootrom version
- Exact command you ran
- Full terminal output (redact anything sensitive)
- Whether `gaster`/`irecovery`/`iproxy` were auto-downloaded or supplied manually

## Out of scope

- This project does not include or distribute `.img4` boot files, SHSH blobs, or APTickets. You must supply your own, built from your own signing setup.
- This is not a general jailbreak installer — it's a low-level boot/SSH helper on top of `gaster` and `irecovery`.
