#!/bin/bash
set -uo pipefail

status=0
for file in mkosi.build scripts/*.sh; do
    bash -n "$file" || status=1
done
for file in packages/*/PKGBUILD; do
    bash -n "$file" || status=1
done

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -x mkosi.build scripts/*.sh || status=1
fi
if command -v actionlint >/dev/null 2>&1; then
    actionlint || status=1
fi
if command -v mkosi >/dev/null 2>&1; then
    for profile in server common; do
        mkosi --profile base --profile "$profile" cat-config >/dev/null || status=1
    done
fi

exit "$status"
