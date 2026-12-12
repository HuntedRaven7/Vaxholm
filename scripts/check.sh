#!/bin/bash
set -uo pipefail

status=0
for file in scripts/*.sh mkosi.prepare; do
    bash -n "$file" || status=1
done
for file in packages/*/PKGBUILD; do
    bash -n "$file" || status=1
done

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -x scripts/*.sh mkosi.prepare || status=1
else
    echo "warning: shellcheck not found; skipping shell lint" >&2
fi
if command -v actionlint >/dev/null 2>&1; then
    actionlint || status=1
else
    echo "warning: actionlint not found; skipping workflow lint" >&2
fi
if command -v mkosi >/dev/null 2>&1; then
    mkosi --profile base --profile common --profile workstation cat-config >/dev/null || status=1
else
    echo "warning: mkosi not found; skipping config check" >&2
fi

pin_file=.github/mkosi.pin
pin=$(cat "$pin_file" 2>/dev/null || true)
if [[ ! $pin =~ ^[0-9a-f]{40}$ ]]; then
    echo "error: $pin_file must contain a 40-character hex commit" >&2
    status=1
fi

workflow=.github/workflows/images.yml
if [[ -f $workflow ]]; then
    if ! grep -Fq '.github/mkosi.pin' "$workflow" || ! grep -Fq 'git+https://github.com/systemd/mkosi.git@' "$workflow"; then
        echo "error: $workflow does not install the pinned mkosi commit" >&2
        status=1
    fi
    for spec in \
        'raw.githubusercontent.com/anchore/syft/v1.57.2/install.sh' \
        'raw.githubusercontent.com/aquasecurity/trivy/v0.77.0/contrib/install.sh' \
        'cosign/releases/download/v2.6.2/' \
        "version: '1.4.0'" \
        'actionlint@v1.7.12' \
        'actions/download-artifact@d3f86a106a0bac45b974a628896c90dbdf5c8093'; do
        if ! grep -Fq "$spec" "$workflow"; then
            echo "error: $workflow missing pin: $spec" >&2
            status=1
        fi
    done
else
    echo "error: $workflow missing" >&2
    status=1
fi

shopt -s nullglob
transfers=(mkosi.extra/usr/lib/sysupdate.d/*.transfer)
if (( ${#transfers[@]} == 0 )); then
    echo "error: no installed sysupdate transfers found" >&2
    status=1
fi
for file in "${transfers[@]}"; do
    if ! grep -Eq '^Verify=true$' "$file"; then
        echo "error: $file lacks Verify=true" >&2
        status=1
    fi
done
if [[ ! -f mkosi.extra/usr/lib/systemd/import-pubring.pgp ]]; then
    echo "error: vendor pubring mkosi.extra/usr/lib/systemd/import-pubring.pgp missing" >&2
    status=1
fi

installer=mkosi.profiles/installer/mkosi.conf
if ! grep -Eq '^[[:space:]]+root=tmpfs$' "$installer" || \
   ! grep -Eq '^[[:space:]]+mount\.usr=dissect$' "$installer" || \
   grep -Eq '^[[:space:]]+root=dissect$' "$installer"; then
    echo "error: $installer must use root=tmpfs with mount.usr=dissect" >&2
    status=1
fi

target_dropin=mkosi.profiles/installer/mkosi.extra/usr/lib/systemd/system/system-install.target.d/10-vaxholm-installer.conf
service_dropin=mkosi.profiles/installer/mkosi.extra/usr/lib/systemd/system/systemd-sysinstall.service.d/10-vaxholm-installer.conf
if ! grep -Fxq 'Wants=systemd-sysinstall.service' "$target_dropin"; then
    echo "error: $target_dropin must pull in systemd-sysinstall.service" >&2
    status=1
fi
if ! grep -Fxq 'FailureAction=' "$service_dropin" || \
   ! grep -Fq 'run-installer.mount' "$service_dropin"; then
    echo "error: $service_dropin must order after run-installer.mount and clear FailureAction" >&2
    status=1
fi

quadlet=mkosi.extra/etc/containers/systemd/oras-proxy.container
if ! grep -Eq '^Image=ghcr\.io/tulilirockz/oras-proxy@sha256:[0-9a-f]{64}$' "$quadlet" || \
   grep -Fq 'oras-proxy:latest' "$quadlet"; then
    echo "error: $quadlet must pin oras-proxy by digest" >&2
    status=1
fi

exit "$status"
