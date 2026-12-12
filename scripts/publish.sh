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

if (( ${#refs[@]} == 0 )); then
    echo "no artifacts to publish in $output" >&2
    exit 1
fi

results=$(mktemp -d)
trap 'rm -rf "$results"' EXIT

status=0
pids=()
running=0
for i in "${!refs[@]}"; do
    (
        ref=${refs[$i]}
        log=$results/$i.log
        if ! oras push --artifact-platform "${platforms[$i]}" "$ref" "${names[$i]}" > "$log" 2>&1; then
            cat "$log" >&2
            exit 1
        fi
        pushed=$(grep -oE 'Digest:[[:space:]]+sha256:[0-9a-f]{64}' "$log" | tail -n1 | awk '{print $2}')
        digest=$(oras resolve "$ref")
        if [[ ! $digest =~ ^sha256:[0-9a-f]{64}$ ]]; then
            echo "invalid digest for $ref: $digest" >&2
            exit 1
        fi
        if [[ -n $pushed && $pushed != "$digest" ]]; then
            echo "digest mismatch for $ref: pushed $pushed, resolved $digest" >&2
            exit 1
        fi
        printf '%s\t%s\t%s\n' "$ref" "$digest" "${repos[$i]}" > "$results/$i"
    ) &
    pids+=("$!")
    running=$((running + 1))
    if (( running >= 8 )); then
        for pid in "${pids[@]}"; do
            wait "$pid" || status=1
        done
        pids=()
        running=0
    fi
done
for pid in "${pids[@]}"; do
    wait "$pid" || status=1
done
(( status == 0 )) || exit 1

: > ../publish.digests
declare -A canonical=()
for i in "${!refs[@]}"; do
    IFS=$'\t' read -r ref digest repo < "$results/$i"
    printf '%s\t%s\t%s\n' "$ref" "$digest" "$repo" >> ../publish.digests
    canonical["$registry/$repo@$digest"]=1
done
printf '%s\n' "${!canonical[@]}" | sort > ../publish.refs

if [[ ${COSIGN:-1} == 1 ]] && command -v cosign >/dev/null 2>&1; then
    for target in "${!canonical[@]}"; do
        cosign sign --yes "$target"
    done
fi
