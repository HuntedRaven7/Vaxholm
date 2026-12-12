# Building, installing and updating

## Requirements

- mkosi at the commit in `.github/mkosi.pin` (`MinimumVersion=26~devel`); CI installs that exact commit. Arch packages are built inside mkosi's tools tree, so the host does not need pacman.
- `just`, `oras`, `cosign`, `syft`, `trivy`, `gpg` for the full workflow.
- x86-64 for the workstation image; several packages in the full desktop set are x86-64 only.

## Keys

```sh
just genkey
```

This writes `mkosi.key` and `mkosi.crt`. Keep the key private; enroll the certificate in firmware before expecting Secure Boot to validate the image. CI reads the same files from the `MKOSI_KEY` and `MKOSI_CRT` secrets. When they are absent it generates ephemeral keys, which are fine for pull-request builds but not for published updates.

## Build

```sh
just check
just build workstation
```

`mkosi.prepare` builds every PKGBUILD under `packages/` and places the resulting packages in mkosi's local repository. `VolatilePackages=` installs them into the workstation image.

Artifacts land in `mkosi.output/`: one UKI per image plus split `usr`, `usr-verity`, `usr-verity-sig`, `root`, `home` and `esp` disk images.

## First install

Boot any Linux rescue environment with `systemd-repart` available and write the whole disk image:

```sh
sudo dd if=mkosi.output/vaxholm-workstation_<version>_x86-64.raw of=/dev/<disk> bs=4M status=progress conv=fsync
sudo systemd-repart --dry-run=no /dev/<disk>
```

`systemd-repart` grows `root` and `home` to fill the disk on first boot because their definitions are installed under `/usr/lib/repart.d/`. Confirm the target device before running `dd`.

For a USB that runs stock `systemd-sysinstall`, build the local-only installer image after a workstation build:

```sh
just build-installer workstation
sudo dd if=mkosi.output/vaxholm-installer_<version>_x86-64.raw of=/dev/<usb> bs=4M status=progress conv=fsync
```

CI builds only the workstation image; the installer profile is never published.

## Updates

Both images ship an oras-proxy quadlet that exposes `ghcr.io/huntedraven7/vaxholm` at `http://oras-proxy:9676/`. The `mkosi.sysupdate/` files define the build-time partition transfers; the installed OTA transfers are the `mkosi.extra/usr/lib/sysupdate.d/*.transfer` files, which have `Verify=true` and validate signatures with the vendored `/usr/lib/systemd/import-pubring.pgp`. On a machine with a different proxy host, replace the `Path=` line in those four installed transfer files with the real address.

Check and apply updates:

```sh
systemd-sysupdate list
systemd-sysupdate update --reboot
```

The transfers update the UKI and the signed, verity-protected `usr`, `usr-verity` and `usr-verity-sig` partitions. The image policy in the UKI command line rejects anything not signed by `mkosi.crt`.

## Publishing

```sh
just scan
just checksums
just publish
```

`publish` pushes each artifact to an immutable version tag `$IMAGE_REGISTRY/<component>:<version>_<arch>[_<guid>]` with `oras`, resolves the manifest digest, writes `publish.digests` as `image<TAB>digest<TAB>repo` and `publish.refs` as `repository@digest` lines, then signs each unique digest with `cosign`. CI verifies those signatures before moving the digest to the `testing` or `stable` channel tag and attests the SBOM to the canonical digest. Both channels use `IMAGE_REGISTRY=ghcr.io/huntedraven7/vaxholm`; testing versions are prefixed with `testing-`, for example `ghcr.io/huntedraven7/vaxholm/workstation:testing-20261211190000_x86-64`. Set `COSIGN=0` to skip signing locally. `checksums.sh` signs `SHA256SUMS` with `GPG_KEY_ID` when that variable is set; CI publishes `SHA256SUMS` and `SHA256SUMS.gpg` to versioned immutable tags and signs them with cosign. Verify a download with `gpg --verify SHA256SUMS.gpg SHA256SUMS` after importing the corresponding public key.

## Workstation session

`ly` starts the Umbriel Wayland session from `/usr/share/wayland-sessions/`. Quickshell reads `/etc/xdg/quickshell/vaxholm/shell.qml`; rofi reads `/etc/xdg/rofi/config.rasi`. Umbriel uses the configuration shipped in its package until a user config exists.
