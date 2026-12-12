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
    uki=$(ls -t mkosi.output/vaxholm-{{profile}}_*.efi | head -n1)
    # Keep the disk UKI outside EFI/Linux so systemd-boot only offers the installer UKI.
    mkdir -p mkosi.profiles/installer/mkosi.extra/efi/vaxholm
    cp "$uki" mkosi.profiles/installer/mkosi.extra/efi/vaxholm/vaxholm-workstation.efi
    args=(--profile base --profile installer --image-version "$(date -u +%Y%m%d%H%M%S)" -f)
    if [[ "{{use_container}}" == 1 ]]; then
        just build-container-image
        args+=(--tools-tree= --build-package=)
        exec podman run --rm --security-opt label=disable --privileged \
            --tmpfs /tmp:rw,exec,size=16g \
            -v "$PWD:/work" -w /work {{container_image}} \
            bash -c 'mkosi -f clean && exec mkosi "$@"' mkosi "${args[@]}"
    fi
    exec {{mkosi}} "${args[@]}"

scan:
    ./scripts/scan.sh {{output}}

checksums:
    ./scripts/checksums.sh {{output}}

publish:
    IMAGE_REGISTRY={{registry}} ./scripts/publish.sh {{output}}
