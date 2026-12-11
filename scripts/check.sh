#!/bin/bash
set -uo pipefail

status=0
for file in scripts/*.sh mkosi.profiles/workstation/mkosi.build; do
    bash -n "$file" || status=1
done
for file in packages/*/PKGBUILD; do
    bash -n "$file" || status=1
done

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -x scripts/*.sh mkosi.profiles/workstation/mkosi.build || status=1
fi
if command -v actionlint >/dev/null 2>&1; then
    actionlint || status=1
fi
if command -v mkosi >/dev/null 2>&1; then
    mkosi --profile base --profile server cat-config >/dev/null || status=1
    mkosi --profile base --profile common --profile workstation cat-config >/dev/null || status=1
fi

exit "$status"
