#!/bin/bash
set -euo pipefail

registry=${IMAGE_REGISTRY:-ghcr.io/huntedraven7/vaxholm}
output=${1:-mkosi.output}

cd "$output"
shopt -s nullglob

refs=()
names=()
platforms=()
repos=()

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
    refs+=("$registry/$repo:$tag")
    names+=("$name")
    platforms+=("linux/$platform")
    repos+=("$repo")
done

manifest=$(mktemp)
trap 'rm -f "$manifest"' EXIT
for i in "${!refs[@]}"; do
    printf '%s\t%s\t%s\n' "${refs[$i]}" "${names[$i]}" "${platforms[$i]}" >> "$manifest"
done
printf '%s\n' "${refs[@]}" > ../publish.refs

running=0
while IFS=$'\t' read -r ref name platform; do
    oras push --artifact-platform "$platform" "$ref" "$name" &
    running=$((running + 1))
    if (( running >= 8 )); then
        wait -n
        running=$((running - 1))
    fi
done < "$manifest"
wait

if [[ ${COSIGN:-1} == 1 ]] && command -v cosign >/dev/null 2>&1; then
    declare -A signed=()
    for i in "${!refs[@]}"; do
        repo=${repos[$i]}
        [[ -n ${signed[$repo]:-} ]] && continue
        signed[$repo]=1
        cosign sign --yes "${refs[$i]}"
    done
fi
