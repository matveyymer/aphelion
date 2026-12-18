#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
target="$root/Resources/SkySegmentation.mlpackage"
revision=0072739591cf0074bfb5d57a32810e7085b15f4c
base="https://huggingface.co/melmass/skyseg-coreml/resolve/$revision/SkySegmentation.mlpackage"
staging="$(mktemp -d)"
trap 'rm -rf "$staging"' EXIT
fetch() {
    local relative="$1" digest="$2"
    mkdir -p "$staging/$(dirname "$relative")"
    curl --fail --silent --show-error --location --retry 3 --connect-timeout 20 --max-time 180 \
        "$base/$relative" -o "$staging/$relative"
    printf '%s  %s\n' "$digest" "$staging/$relative" | shasum -a 256 -c -
}
fetch 'Manifest.json' '5e052e2066110f56df5ba9bad1994bd70a29f9ba8e5f5be9139dd37092a1e6a0'
fetch 'Data/com.apple.CoreML/model.mlmodel' 'e7bdf3db8311bcbf234cb5f8588ca35eb56960ceb74b3800f992d548df23e459'
fetch 'Data/com.apple.CoreML/weights/weight.bin' '432cc9d7de9c19b9c9ba8309af3f120cfa9df5d273263a6269233cc61f60c869'
mkdir -p "$target"
cp -R "$staging/." "$target"
