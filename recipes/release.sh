#!/usr/bin/env bash
# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

# recipes/release.sh -- the PinePhone release files into $OUT ("phe image release -b pinephone", run on the host after
# every component is built), development images for now:
#   phorepoc-pinephone-update.img.gz   the image alone, to push to a phone's slot B with phe device push
#   phorepoc-pinephone-user-sdcard.img.gz  THE card to write (production layout, 2026-12-17): recovery (the golden
#                                      image) in P1, the image in slot B, ONE C: and E: for the rest -- ~10.1 GiB minimum
#                                      (sd_layout.py PHOREPOC_CARD_LAYOUT=production)
#   phorepoc-pinephone-dev-sdcard.img.gz   the development card: the dev layout (the arm64 image's C: beside the 32-bit
#                                      one; ~18.1 GiB before E:), the golden image in slot A, the image in slot B
#   u-boot-source-*.tar                the source of the U-Boot the card embeds (its licence asks us to offer it)
set -eu
: "${OUT:?run it with phe image release -b pinephone}" "${PHOREPOC_BUILD:?}" "${PHOREPOC_ADAPTATIONS:?}"
# the SoC's entry shim (its host recipe: the first of the board's repositories that has one)
for r in $(echo "$PHOREPOC_ADAPTATIONS" | tr : ' '); do
	[ -f "$r/recipes/host/shim.sh" ] && { bash "$r/recipes/host/shim.sh" "$PHOREPOC_BUILD"; break; }
done
phe image zdata -b pinephone
phe image skin -b pinephone
phe image recipe image -b pinephone
phe image recipe golden -b pinephone
sudo -n chown -R "$(id -u):$(id -g)" "$PHOREPOC_BUILD" 2>/dev/null || true   # (the container wrote it as root)
# the SD card (on the host: its script runs docker for the FAT tools + Debian's U-Boot)
mkdir -p "$OUT"
for layout in production:user dev:dev; do
	(cd "$(dirname "$0")/../os" && O="$PHOREPOC_BUILD/pinephone" RELEASE=dev PHOREPOC_CARD_LAYOUT="${layout%%:*}" bash tools/phorepoc-arm/make_pinephone_sd.sh)
	cp --sparse=always "$PHOREPOC_BUILD/pinephone/phorepoc-pinephone-sd.img" "$OUT/phorepoc-pinephone-${layout#*:}-sdcard.img"
done
cp "$PHOREPOC_BUILD/pinephone/symbian.img" "$OUT/phorepoc-pinephone-update.img"
# gzip, not xz (2026-12-17): balenaEtcher's xz path failed for users (adaptation-pinephone #1); every writer reads .gz
gzip -6 -n -f "$OUT/phorepoc-pinephone-user-sdcard.img" "$OUT/phorepoc-pinephone-dev-sdcard.img" "$OUT/phorepoc-pinephone-update.img"
cp "$PHOREPOC_BUILD"/pinephone/uboot/u-boot-source-*.tar "$OUT/"
