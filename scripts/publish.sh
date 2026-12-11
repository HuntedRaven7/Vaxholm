#!/bin/bash
set -euo pipefail

registry=${IMAGE_REGISTRY:-ghcr.io/huntedraven7/vaxholm}
output=${1:-mkosi.output}

cd "$output"
shopt -s nullglob

for artifact in *; do
    name=$artifact

    case "$name" in
        *.efi)
            version=$(cut -f2 -d_ <<< "$name")
            arch=$(cut -f3 -d_ <<< "$name" | cut -f1 -d.)
            repo=uki
            tag="${version}_${arch}"
            ;;
        *.usr-*.raw)
            version=$(cut -f2 -d_ <<< "$name")
            arch=$(cut -f3 -d_ <<< "$name" | cut -f1 -d.)
            repo=$(cut -f3 -d_ <<< "$name" | cut -f2 -d. | sed "s/-${arch}//")
            guid=$(cut -f3 -d_ <<< "$name" | cut -f3 -d.)
            tag="${version}_${arch}_${guid}"
            ;;
        *_*_*.raw)
            repo=$(cut -f1 -d_ <<< "$name")
            repo=${repo#vaxholm-}
            version=$(cut -f2 -d_ <<< "$name")
            arch=$(cut -f3 -d_ <<< "$name" | cut -f1 -d.)
            tag="${version}_${arch}"
            ;;
        *)
            continue
            ;;
    esac

    platform=amd64
    [[ $arch == aarch64 ]] && platform=arm64
    reference="$registry/$repo:$tag"

    oras push --artifact-platform "linux/$platform" "$reference" "$name"
    if [[ ${COSIGN:-1} == 1 ]] && command -v cosign >/dev/null 2>&1; then
        cosign sign --yes "$reference"
    fi
done
