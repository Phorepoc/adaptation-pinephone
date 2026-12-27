#!/usr/bin/env bash
# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

# recipes/image-arm64.sh -- the PinePhone 64-bit image: the slot B update image, as recipes/image.sh makes the 32-bit
# one (phorepoc-pinephone-update.img). Runs on Linux inside the arm64 toolchain container.
#   1. adaptation-arm64 recipes/kernel.sh with this board layer (os/board/arm64, board-arm64.conf): the kernel, the
#      A64 hooks and the board's facts, with the 64-bit ROM file list (PORF, pdk tools/p64rom.py) linked in when
#      ROMFILES (default <build>/rom/romfiles64.bin) exists -> <build>/arm64/Image
#   2. the slot B image: the raw Image (entry at its first byte, boot.cmd copies slot B to 0x40200000 and jumps there
#      in EL2), padded to at least 1 MiB + 4 KiB (the 32-bit images' 1 MiB shim area + a tail: a smaller slot B image
#      never started), at most slot B's 1 GiB -> <build>/pinephone-arm64/<ASSET>-update.img
# P64_RELEASE + P64_IMAGES = make the ROM file list first ([0/2] below). NOROM=1 = the kernel without a ROM file list (the kernel's own checks only). PHOREPOC_ADAPTATION_ARM64 = the
# adaptation-arm64 checkout (default: beside this repository).
set -eu
PDK="${PHOREPOC_PDK:?run it with phe image recipe image-arm64 -b pinephone}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
export PHOREPOC_CORE="${PHOREPOC_CORE:-$PDK/../core}"
export PHOREPOC_BUILD="${PHOREPOC_BUILD:-$PHOREPOC_CORE/build}"
ARM64="${PHOREPOC_ADAPTATION_ARM64:-$HERE/../adaptation-arm64}"
CONF="$HERE/board-arm64.conf"
ASSET="$(sed -n 's/^ASSET=\([^ #]*\).*/\1/p' "$CONF")"
KB="$(sed -n 's/^KERNEL_BOARD=\([^ #]*\).*/\1/p' "$CONF")"
[ -n "$ASSET" ] && [ -n "$KB" ] || { echo "image-arm64: ASSET / KERNEL_BOARD missing in $CONF" >&2; exit 1; }
[ -f "$ARM64/recipes/kernel.sh" ] || { echo "image-arm64: no adaptation-arm64 at $ARM64" >&2; exit 1; }
export KOUT="${KOUT:-$PHOREPOC_BUILD/arm64}"
OUT="$PHOREPOC_BUILD/pinephone-arm64"; mkdir -p "$OUT"
if [ "${NOROM:-0}" = 1 ]; then export ROMFILES=/nonexistent; fi
# the ROM file list from a released 32-bit image (pdk tools/p64romfiles.sh): P64_RELEASE = the 32-bit update image whose
# file list the 64-bit ROM takes, P64_IMAGES = the 64-bit component build's arm64 images. The ROM is NGA as the 32-bit
# PinePhone image (recipes/image.sh NGA default 1; the 64-bit NGA home screen ran clean on the phone); NGA=0 = the
# classic window server. P64_PLUGINS = the build's ECOM registrations (default: beside P64_IMAGES). The record names
# pdk, core and the adaptations at their checkouts.
if [ -n "${P64_RELEASE:-}" ] && [ -z "${ROMFILES:-}" ]; then
  echo "[0/2] ROM file list (from $(basename "$P64_RELEASE"))"
  export ROMFILES="$PHOREPOC_BUILD/rom/romfiles64.bin"; mkdir -p "$(dirname "$ROMFILES")"
  A64="${PHOREPOC_ADAPTATION_A64:-$HERE/../adaptation-a64}"
  # SoP64 (32-bit apps): its prepare recipe's ROM args (Z:\sop64\bin32), when it ran
  SOP="$PHOREPOC_BUILD/sop64/rom.args"; [ -f "$SOP" ] && export P64_EXTRA_ARGS="${P64_EXTRA_ARGS:+$P64_EXTRA_ARGS:}$SOP"
  # virtual machines: the drivers as files and their monitor program (HV=0 = without)
  if [ "${HV:-1}" = 1 ] && [ -f "$ARM64/recipes/hv.sh" ]; then
    IMAGES="${P64_IMAGES:?}" PHOREPOC_ARM64_BOARD="$HERE/$KB" bash "$ARM64/recipes/hv.sh" "$PHOREPOC_BUILD/hv"
    export P64_EXTRA_ARGS="${P64_EXTRA_ARGS:+$P64_EXTRA_ARGS:}$PHOREPOC_BUILD/hv/rom.args"
  fi
  P64_ARCH=arm64 P64_BOARD=pinephone P64_NGA="${NGA:-1}" P64_PLUGINS="${P64_PLUGINS:-$(dirname "${P64_IMAGES:-.}")/plugins}" P64_IMAGES="${P64_IMAGES:?P64_IMAGES = the arm64 images}"   P64_CHECKOUTS="$PDK:$PHOREPOC_CORE:$HERE:$ARM64:$A64${PHOREPOC_KERNEL_LP64:+:$PHOREPOC_KERNEL_LP64}"     bash "$PDK/tools/p64romfiles.sh" "$ROMFILES"
fi

echo "[1/2] kernel ($KB)"
# SoP64: the kernel half of translated 32-bit execution (its prepare recipe lists the sources), when it ran
ADD="$PHOREPOC_BUILD/sop64/kernel.addons"; [ -f "$ADD" ] && export PHOREPOC_KERNEL_ADDONS="${PHOREPOC_KERNEL_ADDONS:+$PHOREPOC_KERNEL_ADDONS|}$(cat "$ADD")"
PHOREPOC_ARM64_BOARD="$HERE/$KB" bash "$ARM64/recipes/kernel.sh"

echo "[2/2] slot B image"
IMG="$KOUT/Image"; UPD="$OUT/$ASSET-update.img"
# the arm64 Image header (kernel.sh's bootstrap): magic "ARM\x64" at 0x38, flags 0xA (LE, 4K pages) at 0x18
[ "$(od -An -tx1 -j56 -N4 "$IMG" | tr -d ' \n')" = 41524d64 ] || { echo "image-arm64: $IMG has no arm64 Image header" >&2; exit 1; }
MIN=1052672; MAX=$((1024 * 1024 * 1024))
cp "$IMG" "$UPD"
sz=$(stat -c %s "$UPD"); [ "$sz" -ge "$MIN" ] || truncate -s "$MIN" "$UPD"
sz=$(stat -c %s "$UPD"); [ "$sz" -le "$MAX" ] || { echo "image-arm64: $sz bytes > slot B (1 GiB)" >&2; exit 1; }
# boot.cmd's boot-config word: with a RAM setting on the card it stores {'PHRM', MB} at 0x402FFFF8 -- image offset
# 0xFFFF8 -- just before the jump. board.env's BOOTCFG_OFF makes the link keep it a hole (__bootcfg); check that it did
ELF="$(dirname "$IMG")/ekern.elf"
bc=$(${TC:-aarch64-linux-gnu-}nm "$ELF" 2>/dev/null | awk '$3=="__bootcfg"{print $1}')
st=$(${TC:-aarch64-linux-gnu-}nm "$ELF" 2>/dev/null | awk '$3=="_start"{print $1}')
[ -n "$bc" ] && [ -n "$st" ] && [ $((0x$bc - 0x$st)) = $((0xFFFF8)) ] || {
  echo "image-arm64: the boot-config word is not a hole at image offset 0xFFFF8 (__bootcfg=$bc _start=$st)" >&2; exit 1; }
sha256sum "$UPD" | sed "s|$OUT/||" > "$UPD.sha256"
echo "image ok: $UPD ($sz bytes, from $(stat -c %s "$IMG") bytes of Image)"
