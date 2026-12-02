#!/usr/bin/env bash
# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

# recipes/release-arm64.sh -- the 64-bit PinePhone release files into $OUT ("phe image release -b pinephone-arm64", run
# after every arm64 component is built): the released 32-bit update image that board-arm64.conf pins (RELEASE32, its
# .img.xz checked against RELEASE32_SHA256) gives the ROM file list, recipes/image-arm64.sh makes the slot B image from
# it and this build's arm64 images. P64_RELEASE = a local 32-bit update image instead of the download.
set -eu
: "${OUT:?run it with phe image release -b pinephone-arm64}" "${PHOREPOC_BUILD:?}"
# phe image release runs this on the host (CI: the bare runner); the build tools (compilers, xorriso, the ROM tools)
# are in the toolchain image, so off a container the recipe runs itself there, with the workspace (the folder holding
# the checkouts and the build tree) at the same path so every path here stays valid
if [ ! -f /.dockerenv ] && [ -n "${PHOREPOC_IMAGE:-}" ] && command -v docker >/dev/null; then
  W="$(cd "${PHOREPOC_PDK:?}/.." && pwd)"
  ENVS=(); while IFS= read -r v; do ENVS+=(-e "$v"); done < <(env | sed -n 's/^\(\(PHOREPOC\|P64\|X64\|A64\)_[A-Za-z0-9_]*\|OUT\|NGA\|BUILD_ENV\)=.*/\1/p')
  # a variant's KEY=VALUE pairs (BUILD_ENV: SSM_TEST=phebench ...) reach the ROM tools as they reach the components
  for kv in ${BUILD_ENV:-}; do ENVS+=(-e "$kv"); done
  exec docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$W:$W" -w "$PWD" "${ENVS[@]}" "$PHOREPOC_IMAGE" bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
fi
HERE="$(cd "$(dirname "$0")/.." && pwd)"
CONF="$HERE/board-arm64.conf"
conf() { sed -n "s/^$1=\([^ #]*\).*/\1/p" "$CONF"; }
ASSET="$(conf ASSET)"; TAG="$(conf RELEASE32)"; SUM="$(conf RELEASE32_SHA256)"
# a release (release.yml builds this after the 32-bit image of the same version is published): the ROM file list is
# that release's own update image, checked against the release's SHA256SUMS. A variant build uses the pinned RELEASE32.
if [ -z "${P64_RELEASE:-}" ] && [ -n "${PHOREPOC_IMAGE_VERSION:-}" ]; then
  url="https://github.com/Phorepoc/adaptation-pinephone/releases/download/$PHOREPOC_IMAGE_VERSION"
  sums="$(curl -fsSL "$url/SHA256SUMS")" || { echo "release-arm64: no 32-bit release $PHOREPOC_IMAGE_VERSION (release.yml publishes it first)" >&2; exit 1; }
  TAG="$PHOREPOC_IMAGE_VERSION"; SUM="$(echo "$sums" | awk '$2 == "phorepoc-pinephone-update.img.xz" { print $1 }')"
  [ -n "$SUM" ] || { echo "release-arm64: $TAG's SHA256SUMS lists no phorepoc-pinephone-update.img.xz" >&2; exit 1; }
fi
if [ -z "${P64_RELEASE:-}" ]; then
  [ -n "$TAG" ] && [ -n "$SUM" ] || { echo "release-arm64: RELEASE32 / RELEASE32_SHA256 missing in $CONF" >&2; exit 1; }
  xz="$PHOREPOC_BUILD/rom/release32-$TAG.img.xz"; mkdir -p "$(dirname "$xz")"
  if ! echo "$SUM  $xz" | sha256sum -c --status 2>/dev/null; then
    echo "release-arm64: the 32-bit release $TAG"
    curl -fsSL -o "$xz" "https://github.com/Phorepoc/adaptation-pinephone/releases/download/$TAG/phorepoc-pinephone-update.img.xz"
    echo "$SUM  $xz" | sha256sum -c --status || { echo "release-arm64: $TAG's update image does not match RELEASE32_SHA256" >&2; exit 1; }
  fi
  export P64_RELEASE="${xz%.xz}"; xz -dc "$xz" > "$P64_RELEASE"
fi
export P64_IMAGES="${P64_IMAGES:-$PHOREPOC_BUILD/arm64img}"
bash "$HERE/recipes/image-arm64.sh"
mkdir -p "$OUT"
cp "$PHOREPOC_BUILD/pinephone-arm64/$ASSET-update.img" "$OUT/"
# compressed like the 32-bit update image (release.sh); SHA256SUMS-arm64 covers the .xz
xz -T0 -6 -f "$OUT/$ASSET-update.img"
