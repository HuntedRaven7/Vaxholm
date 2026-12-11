set shell := ["bash", "-euo", "pipefail", "-c"]

mkosi := env_var_or_default("MKOSI", "mkosi")
registry := env_var_or_default("IMAGE_REGISTRY", "ghcr.io/huntedraven7")
output := "mkosi.output"

genkey:
    {{mkosi}} genkey

check:
    ./scripts/check.sh

build profile:
    #!/usr/bin/env bash
    set -euo pipefail
    profiles=(base)
    if [[ "{{profile}}" == workstation ]]; then profiles+=(common); fi
    profiles+=("{{profile}}")
    args=()
    for p in "${profiles[@]}"; do args+=(--profile "$p"); done
    exec {{mkosi}} "${args[@]}" --image-version "$(date -u +%Y%m%d%H%M%S)" -f

build-testing profile:
    #!/usr/bin/env bash
    set -euo pipefail
    profiles=(base)
    if [[ "{{profile}}" == workstation ]]; then profiles+=(common); fi
    profiles+=("{{profile}}" testing)
    args=()
    for p in "${profiles[@]}"; do args+=(--profile "$p"); done
    exec {{mkosi}} "${args[@]}" --image-version "$(date -u +%Y%m%d%H%M%S)" -f

scan:
    ./scripts/scan.sh {{output}}

checksums:
    ./scripts/checksums.sh {{output}}

publish:
    IMAGE_REGISTRY={{registry}} ./scripts/publish.sh {{output}}
