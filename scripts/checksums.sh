#!/bin/bash
set -euo pipefail

output=${1:-mkosi.output}
( cd "$output" && sha256sum -- ./*.raw ./*.efi ) | sed 's|  \./|  |' > SHA256SUMS

if [[ -n ${GPG_KEY_ID:-} ]]; then
    gpg --batch --yes --pinentry-mode loopback \
        --passphrase "${GPG_PASSPHRASE:-}" \
        --local-user "$GPG_KEY_ID" \
        --output SHA256SUMS.gpg --detach-sign SHA256SUMS
fi
