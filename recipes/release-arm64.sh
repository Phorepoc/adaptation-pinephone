#!/usr/bin/env bash
# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

# recipes/release-arm64.sh -- the 64-bit PinePhone release files into $OUT ("phe image release -b pinephone-arm64", run
# after every arm64 component is built): the released 32-bit update image that board-arm64.conf pins (RELEASE32, its
# .img.gz -- .img.xz up to v0.22.x -- checked against RELEASE32_SHA256) gives the ROM file list, recipes/image-arm64.sh makes the slot B image from
# it and this build's arm64 images. P64_RELEASE = a local 32-bit update image instead of the download.
set -eu
: "${OUT:?run it with phe image release -b pinephone-arm64}" "${PHOREPOC_BUILD:?}"
# phe image release runs this on the host (CI: the bare runner); the build tools (compilers, xorriso, the ROM tools)
# are in the toolchain image, so off a container the recipe runs itself there, with the workspace (the folder holding
# the checkouts and the build tree) at the same path so every path here stays valid
# the SD cards ($ASSET-user-sdcard.img.gz / $ASSET-dev-sdcard.img.gz, any card writer): the slot B image installed on a card, the 32-bit card's layout
# and boot script (make_pinephone_sd.sh RELEASE=1, which needs docker: run on the host after the container part)
sd_card() {
  local conf="$(cd "$(dirname "$0")/.." && pwd)/board-arm64.conf" a bc="" o="$PHOREPOC_BUILD/pinephone-arm64/sd"
  local asset; asset="$(sed -n 's/^ASSET=\([^ #]*\).*/\1/p' "$conf")"
  for a in ${PHOREPOC_ADAPTATIONS//:/ } "${PHOREPOC_PDK:-.}/../adaptation-a64"; do
    [ -f "$a/os/src/phorepoc-arm/a64/boot.cmd" ] && { bc="$a/os/src/phorepoc-arm/a64/boot.cmd"; break; }
  done
  [ -n "$bc" ] || { echo "release-arm64: no adaptation-a64 boot.cmd for the SD card" >&2; return 1; }
  rm -rf "$o"; mkdir -p "$o"
  gzip -dc "$OUT/$asset-update.img.gz" > "$o/symbian.img"
  local os; os="$(cd "$(dirname "$0")/../os" && pwd)"
  (cd "$os" && py_=$(command -v python3 || command -v py) && "$py_" tools/phorepoc-arm/mkbootscr.py "$bc" "$o/boot.scr" "Phorepoc PinePhone" >/dev/null) || return 1
  # two cards: -user = the production layout (one C:, ~10.1 GiB minimum), -dev = the dev layout (sd_layout.py)
  local layout
  for layout in production:user dev:dev; do
    (cd "$os" && O="$o" RELEASE=1 PHOREPOC_CARD_LAYOUT="${layout%%:*}" bash tools/phorepoc-arm/make_pinephone_sd.sh) || return 1
    mv -f "$o/phorepoc-pinephone-sd.img" "$OUT/$asset-${layout#*:}-sdcard.img"
    gzip -6 -n -f "$OUT/$asset-${layout#*:}-sdcard.img"
  done
  [ -d "$o/uboot" ] && cp -f "$o"/uboot/u-boot-source-*.tar "$OUT/" 2>/dev/null || true
  echo "release-arm64: $OUT/$asset-user-sdcard.img.gz $OUT/$asset-dev-sdcard.img.gz"
}
if [ ! -f /.dockerenv ] && [ -n "${PHOREPOC_IMAGE:-}" ] && command -v docker >/dev/null; then
  W="$(cd "${PHOREPOC_PDK:?}/.." && pwd)"
  ENVS=(); while IFS= read -r v; do ENVS+=(-e "$v"); done < <(env | sed -n 's/^\(\(PHOREPOC\|P64\|X64\|A64\)_[A-Za-z0-9_]*\|OUT\|NGA\|BUILD_ENV\)=.*/\1/p')
  # a variant's KEY=VALUE pairs (BUILD_ENV: SSM_TEST=phebench ...) reach the ROM tools as they reach the components
  for kv in ${BUILD_ENV:-}; do ENVS+=(-e "$kv"); done
  # the build tree was made in a container with these fixed names (phe component build), and the links in it that give the
  # headers their other spellings (build/casefix) name them: without the mounts what a recipe compiles finds no such header
  MOUNTS=(-v "${PHOREPOC_BUILD}:/build:ro" -v "${PHOREPOC_CORE:?}:/core:ro" -v "${PHOREPOC_OS_ROOT:-$PHOREPOC_CORE/os}:/os:ro" \
          -v "${PHOREPOC_SYMBIAN:-$PHOREPOC_CORE/symbian}:/symbian:ro")
  docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$W:$W" "${MOUNTS[@]}" -w "$PWD" "${ENVS[@]}" "$PHOREPOC_IMAGE" bash "$(cd "$(dirname "$0")" && pwd)/$(basename "$0")" "$@"
  sd_card
  exit
fi
HERE="$(cd "$(dirname "$0")/.." && pwd)"
CONF="$HERE/board-arm64.conf"
conf() { sed -n "s/^$1=\([^ #]*\).*/\1/p" "$CONF"; }
ASSET="$(conf ASSET)"; TAG="$(conf RELEASE32)"; SUM="$(conf RELEASE32_SHA256)"
# a release (release.yml builds this after the 32-bit image of the same version is published): the ROM file list is
# that release's own update image, checked against the release's SHA256SUMS. A variant build uses the pinned RELEASE32.
if [ -z "${P64_RELEASE:-}" ] && [ -n "${PHOREPOC_IMAGE_VERSION:-}" ]; then
  url="https://github.com/Phorepoc/adaptation-pinephone/releases/download/$PHOREPOC_IMAGE_VERSION"
  sums="$(curl -fsSL --retry 5 --retry-all-errors "$url/SHA256SUMS")" || { echo "release-arm64: no 32-bit release $PHOREPOC_IMAGE_VERSION (release.yml publishes it first)" >&2; exit 1; }
  TAG="$PHOREPOC_IMAGE_VERSION"; SUM="$(echo "$sums" | awk '$2 ~ /^phorepoc-pinephone-update[.]img[.](gz|xz)$/ { print $1; exit }')"
  [ -n "$SUM" ] || { echo "release-arm64: $TAG's SHA256SUMS lists no phorepoc-pinephone-update.img.gz" >&2; exit 1; }
fi
if [ -z "${P64_RELEASE:-}" ]; then
  [ -n "$TAG" ] && [ -n "$SUM" ] || { echo "release-arm64: RELEASE32 / RELEASE32_SHA256 missing in $CONF" >&2; exit 1; }
  # .img.gz since the gzip switch, .img.xz for older releases (v0.22.x): whichever matches the pinned sha256
  z="$PHOREPOC_BUILD/rom/release32-$TAG.img.z"; mkdir -p "$(dirname "$z")"
  if ! echo "$SUM  $z" | sha256sum -c --status 2>/dev/null; then
    echo "release-arm64: the 32-bit release $TAG"
    for ext in gz xz; do
      curl -fsSL --retry 5 -o "$z" "https://github.com/Phorepoc/adaptation-pinephone/releases/download/$TAG/phorepoc-pinephone-update.img.$ext" 2>/dev/null         && echo "$SUM  $z" | sha256sum -c --status && break
      rm -f "$z"
    done
    [ -f "$z" ] || { echo "release-arm64: $TAG's update image does not match RELEASE32_SHA256" >&2; exit 1; }
  fi
  export P64_RELEASE="${z%.z}"
  if [ "$(head -c 2 "$z" | od -An -tx1 | tr -d ' ')" = 1f8b ]; then gzip -dc "$z" > "$P64_RELEASE"; else xz -dc "$z" > "$P64_RELEASE"; fi
fi
export P64_IMAGES="${P64_IMAGES:-$PHOREPOC_BUILD/arm64img}"
bash "$HERE/recipes/image-arm64.sh"
mkdir -p "$OUT"
cp "$PHOREPOC_BUILD/pinephone-arm64/$ASSET-update.img" "$OUT/"
# compressed like the 32-bit update image (release.sh); SHA256SUMS-arm64 covers the .gz
gzip -6 -n -f "$OUT/$ASSET-update.img"
# (off docker, e.g. a local run in the toolchain container: the SD card needs make_pinephone_sd.sh's docker step)
if [ ! -f /.dockerenv ] && command -v docker >/dev/null; then sd_card; else echo "release-arm64: no docker here: no SD card image"; fi
