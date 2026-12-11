# Vaxholm

Arch-based, image-based operating system built with [mkosi](https://github.com/systemd/mkosi). It builds a server image and a workstation image on top of one shared base layer. The mkosi profile names are `server` and `common`:

- `server`: headless server image with SSH, podman and an oras-proxy quadlet for updates.
- `common`: workstation image with Umbriel from git main, Quickshell, rofi, voxtype and the wider desktop package set.

There is no ISO build. mkosi has no ISO output format (upstream issue #1220), and the images are distributed as discoverable disk images through [oras-proxy](https://github.com/tulilirockz/oras-proxy). The first install writes a disk image to a device; later updates come from `systemd-sysupdate` over HTTP.

## Layout

| Path | Purpose |
| --- | --- |
| `mkosi.conf`, `mkosi.conf.d/` | shared build, output, signing and partition settings; profiles are selected with `--profile base --profile server` or `--profile base --profile common` |
| `mkosi.profiles/base/` | packages present in both images |
| `mkosi.profiles/server/`, `mkosi.profiles/common/` | variant packages, configs and image IDs |
| `mkosi.repart/`, `mkosi.sysupdate/` | DDI partition layout and update transfers |
| `mkosi.extra/` | files installed into both images |
| `packages/` | vendored PKGBUILDs, built into a local pacman repository by `mkosi.build` |
| `scripts/`, `Justfile` | check, scan, checksum and publish commands |
| `.github/workflows/` | CI: config checks, build, SBOM, CVE scan, signing, publish |

## Quick start

```sh
mkosi genkey              # once; keep mkosi.key private
just check                # syntax and config checks
just build server         # or: just build common (workstation)
```

See [docs/INSTALL.md](docs/INSTALL.md) for first-install, updates, key handling and signing.

## Security

Images use Secure Boot signing, dm-verity on `/usr`, PCR signing, and a signed image policy in the UKI command line. CI produces an SPDX SBOM, fails on Critical/High CVEs, signs OCI artifacts with cosign, and publishes GPG-signed SHA256 checksums.

## Channels

`main` builds and checks only. Pushes to `testing` publish to `ghcr.io/huntedraven7/testing/...` using images built with `--profile testing`. Pushes to `stable` publish to `ghcr.io/huntedraven7/...`. Image IDs and artifact names are identical across channels; the proxy inside each image points at its own registry namespace. Promote by merging `testing` into `stable`, then letting the `stable` build publish. Switching an installed machine between channels needs a reinstall because the update source is baked into the image.

## Portability note

An Ubuntu variant is possible with mkosi: it needs a Debian-family package fragment, its own sysupdate metadata and a separate image ID. It is intentionally not implemented here; only the Arch images are supported.
