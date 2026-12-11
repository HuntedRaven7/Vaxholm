# Vaxholm

Arch-based, image-based operating system built with [mkosi](https://github.com/systemd/mkosi). It builds a server image and a workstation image on top of one shared base layer. The image profiles are `server` and `workstation`; `common` is a config-only layer applied to the workstation image:

- `base`: packages and settings shared by both images.
- `server`: headless server image with SSH, podman and an oras-proxy quadlet for updates.
- `common`: workstation-only configs for ly, Quickshell and rofi. No image identity or packages.
- `workstation`: workstation image with Umbriel from git main, Quickshell, rofi, voxtype and the wider desktop package set.

There is no ISO build. mkosi has no ISO output format (upstream issue #1220), and the images are distributed as discoverable disk images through [oras-proxy](https://github.com/tulilirockz/oras-proxy). The first install writes a disk image to a device; later updates come from `systemd-sysupdate` over HTTP.

## Layout

| Path | Purpose |
| --- | --- |
| `mkosi.conf`, `mkosi.conf.d/` | shared build, output, signing and partition settings |
| `mkosi.profiles/base/` | packages present in both images |
| `mkosi.profiles/server/`, `mkosi.profiles/workstation/` | variant packages and image IDs |
| `mkosi.profiles/common/` | workstation-only config files |
| `mkosi.repart/`, `mkosi.sysupdate/` | DDI partition layout and update transfers |
| `mkosi.extra/` | files installed into both images |
| `packages/` | vendored PKGBUILDs, built into a local pacman repository by `mkosi.build` |
| `scripts/`, `Justfile` | check, scan, checksum and publish commands |
| `.github/workflows/` | CI: config checks, build, SBOM, CVE scan, signing, publish |
| `renovate.json` | Renovate rules for action digests, container image tags and PKGBUILD versions |

## Quick start

```sh
mkosi genkey              # once; keep mkosi.key private
just check                # syntax and config checks
just build server         # or: just build workstation
```

See [docs/INSTALL.md](docs/INSTALL.md) for first-install, updates, key handling and signing.

## Security

Images use Secure Boot signing, dm-verity on `/usr`, PCR signing, and a signed image policy in the UKI command line. CI produces an SPDX SBOM, fails on Critical/High CVEs, signs OCI artifacts with cosign, and publishes GPG-signed SHA256 checksums.

## Channels

`testing` is the default branch and the only day-to-day build target. Pushes to it publish to `ghcr.io/huntedraven7/testing/...` using images built with `--profile testing`. `stable` is protected: direct pushes are blocked, including for admins. Promote by opening a pull request from `testing` into `stable`, getting one approval and green `checks`, `build (server)` and `build (workstation)` checks. Merging publishes to `ghcr.io/huntedraven7/...`. Do not fast-forward `stable` outside that PR, or every commit creates two publish runs. Image IDs and artifact names are identical across channels; the proxy inside each image points at its own registry namespace. Switching an installed machine between channels needs a reinstall because the update source is baked into the image.

## Portability note

An Ubuntu variant is possible with mkosi: it needs a Debian-family package fragment, its own sysupdate metadata and a separate image ID. It is intentionally not implemented here; only the Arch images are supported.
