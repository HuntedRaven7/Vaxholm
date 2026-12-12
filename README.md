# Vaxholm

Arch-based, image-based operating system built with [mkosi](https://github.com/systemd/mkosi). It builds one workstation image on top of a shared base layer. The image profiles are `base` and `workstation`; `common` is a config-only layer applied to the workstation image. A server image belongs in a separate repository:

- `base`: packages and settings shared by the workstation layers.
- `common`: workstation-only configs for ly, Quickshell and rofi. No image identity or packages.
- `workstation`: workstation image with Umbriel from git main, Quickshell, rofi, voxtype and the wider desktop package set.

There is no ISO build. mkosi has no ISO output format (upstream issue #1220), and the images are distributed as discoverable disk images through [oras-proxy](https://github.com/tulilirockz/oras-proxy). The first install writes a disk image to a device; later updates come from `systemd-sysupdate` over HTTP.

## Layout

| Path | Purpose |
| --- | --- |
| `mkosi.conf`, `mkosi.conf.d/` | shared build, output, signing and partition settings |
| `mkosi.profiles/base/` | shared workstation packages |
| `mkosi.profiles/workstation/` | workstation packages and image ID |
| `mkosi.profiles/common/` | workstation-only config files |
| `mkosi.repart/`, `mkosi.sysupdate/` | DDI partition layout and update transfers |
| `mkosi.extra/` | files installed into both images |
| `packages/` | vendored PKGBUILDs, built into a local pacman repository by `mkosi.build` |
| `scripts/`, `Justfile` | check, scan, checksum and publish commands |
| `.github/mkosi.pin`, `.github/workflows/` | pinned mkosi commit and CI: config checks, build, SBOM, CVE scan, signing, publish |
| `renovate.json` | Renovate rules for action digests, container image tags and PKGBUILD versions |

## Quick start

```sh
mkosi genkey              # once; keep mkosi.key private
just check                # syntax and config checks
just build workstation
just build-installer workstation   # local-only USB installer image; CI never builds this
```

See [docs/INSTALL.md](docs/INSTALL.md) for first-install, updates, key handling and signing.

## Security

Images use Secure Boot signing, dm-verity on `/usr`, PCR signing, and a signed image policy in the UKI command line. CI uses the mkosi commit pinned in `.github/mkosi.pin`, produces an SPDX SBOM, fails on Critical/High CVEs, and signs OCI artifacts with cosign. Artifacts are pushed to immutable version tags and referenced by digest; CI verifies the signatures before promoting digests to channel tags and attesting the SBOM to the canonical digest. GPG-signed SHA256 checksums are published alongside the images and can be verified with the corresponding public key.

## Channels

`testing` is the default branch and the only day-to-day build target. Pushes to it publish immutable version tags `ghcr.io/huntedraven7/vaxholm/<component>:testing-<version>_<arch>` using a `testing-` version prefix. `stable` is protected: direct pushes are blocked, including for admins. Promote by opening a pull request from `testing` into `stable`, getting one approval and green `checks` and `build (workstation)` checks. Merging publishes version tags `ghcr.io/huntedraven7/vaxholm/<component>:<version>_<arch>` with no `testing-` prefix. In both cases the `testing`/`stable` channel tag is only moved to a verified digest. Local `mkosi.sysupdate/` files describe build-time transfers; installed machines follow the OTA transfers under `/usr/lib/sysupdate.d/` shipped in `mkosi.extra/`. Both channels use the same proxy registry; switching an installed machine between channels needs a reinstall because the version namespace differs.

## Portability note

An Ubuntu variant is possible with mkosi: it needs a Debian-family package fragment and its own sysupdate metadata. It is intentionally not implemented here; only the Arch workstation image is supported.
