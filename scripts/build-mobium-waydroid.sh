#!/usr/bin/env bash
set -euo pipefail

kit=$(cd "$(dirname "$0")/.." && pwd)
project=${DEVENV_ROOT:-$PWD}
mkdir -p "$project/build"
src=$(mktemp -d "$project/build/mobium-src.XXXXXXXX")
trap 'rm -rf "$src"' EXIT

git clone --quiet --depth 1 --branch v0.2.0 https://github.com/mobiumdev/mobium.git "$src"
cd "$src"
[[ $(git rev-parse HEAD) == 56102ab4b12096b87ab221249406c8ab36db04da ]] || {
    echo "Unexpected Mobium revision" >&2
    exit 1
}
git apply --unidiff-zero "$kit/scripts/mobium-waydroid.patch"
go build -mod=readonly -o "$project/build/mobium" ./cmd/mobium
