set shell := ["bash", "-euo", "pipefail", "-c"]

mkosi := env_var_or_default("MKOSI", "mkosi")
registry := env_var_or_default("IMAGE_REGISTRY", "ghcr.io/huntedraven7/vaxholm")
output := "mkosi.output"
use_container := env_var_or_default("VAXHOLM_BUILD_CONTAINER", "1")
container_image := env_var_or_default("VAXHOLM_BUILD_IMAGE", "localhost/vaxholm-mkosi-build:latest")

genkey:
    #!/usr/bin/env bash
    set -euo pipefail
    if [[ "{{use_container}}" == 1 ]]; then
        just build-container-image
        exec podman run --rm --security-opt label=disable --privileged \
            -v "$PWD:/work" -w /work {{container_image}} {{mkosi}} genkey
    fi
    exec {{mkosi}} genkey

check:
    ./scripts/check.sh

build-container-image:
    podman build -t {{container_image}} -f Containerfile .

build profile:
    #!/usr/bin/env bash
    set -euo pipefail
    profiles=(base)
    if [[ "{{profile}}" == workstation ]]; then profiles+=(common); fi
    profiles+=("{{profile}}")
    args=()
    for p in "${profiles[@]}"; do args+=(--profile "$p"); done
    args+=(--image-version "$(date -u +%Y%m%d%H%M%S)" -f)
    if [[ "{{use_container}}" == 1 ]]; then
        just build-container-image
        args+=(--tools-tree= --build-package=)
        exec podman run --rm --security-opt label=disable --privileged \
            --tmpfs /tmp:rw,exec,size=16g \
            -v "$PWD:/work" -w /work {{container_image}} \
            bash -c 'mkosi -f clean && exec mkosi "$@"' mkosi "${args[@]}"
    fi
    exec {{mkosi}} "${args[@]}"

build-testing profile:
    #!/usr/bin/env bash
    set -euo pipefail
    profiles=(base)
    if [[ "{{profile}}" == workstation ]]; then profiles+=(common); fi
    profiles+=("{{profile}}")
    args=()
    for p in "${profiles[@]}"; do args+=(--profile "$p"); done
    args+=(--image-version "testing-$(date -u +%Y%m%d%H%M%S)" -f)
    if [[ "{{use_container}}" == 1 ]]; then
        just build-container-image
        args+=(--tools-tree= --build-package=)
        exec podman run --rm --security-opt label=disable --privileged \
            --tmpfs /tmp:rw,exec,size=16g \
            -v "$PWD:/work" -w /work {{container_image}} \
            bash -c 'mkosi -f clean && exec mkosi "$@"' mkosi "${args[@]}"
    fi
    exec {{mkosi}} "${args[@]}"

build-installer profile:
    #!/usr/bin/env bash
    set -euo pipefail
    just build "{{profile}}"
    payload=$(mktemp -d "$PWD/.installer-payload.XXXXXX")
    trap 'rm -rf "$payload"' EXIT
    payload_rel=${payload##*/}
    mkdir -p "$payload/efi/vaxholm"
    # Keep the disk UKI outside EFI/Linux so systemd-boot only offers the installer UKI.
    uki=$(find mkosi.output -maxdepth 1 -type f -name 'vaxholm-{{profile}}_*.efi' -printf '%T@\t%p\n' | sort -rn | head -n1 | cut -f2-)
    cp "$uki" "$payload/efi/vaxholm/vaxholm-workstation.efi"
    args=(--profile base --profile installer --image-version "$(date -u +%Y%m%d%H%M%S)" -f "--extra-tree=$payload_rel:/")
    if [[ "{{use_container}}" == 1 ]]; then
        just build-container-image
        args+=(--tools-tree= --build-package=)
        podman run --rm --security-opt label=disable --privileged \
            --tmpfs /tmp:rw,exec,size=16g \
            -v "$PWD:/work" -w /work {{container_image}} \
            bash -c 'mkosi -f clean && exec mkosi "$@"' mkosi "${args[@]}"
    else
        {{mkosi}} "${args[@]}"
    fi

scan:
    ./scripts/scan.sh {{output}}

checksums:
    ./scripts/checksums.sh {{output}}

publish:
    IMAGE_REGISTRY={{registry}} ./scripts/publish.sh {{output}}
