#!/usr/bin/env bash
# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

# make_pinephone_sd.sh -- a whole SD-card image for the PinePhone ( "First hardware
# test"), to write with balenaEtcher / dd. Run make_pinephone_image.sh first.
#
# Layout (MBR, not GPT: the A64 boot ROM wants the SPL at 8 KiB, where GPT's table would be). The A64 boot ROM reads
# the SD card BEFORE the eMMC, so the phone boots this card when it is in and its own eMMC system (Mobian, the
# fallback) when it is out -- nothing on the eMMC is touched. Partition NUMBERS (user, 2026-10-07) vs physical order:
#   raw   8 KiB         u-boot-sunxi-with-spl.bin (Debian's u-boot-sunxi, pinephone build: SPL + ATF + U-Boot)
#   raw   sector 4096   the kernel's SD log (slot A; slot B's follows) -- a64_glue.cpp KSdLogSector
#   raw   sector 6144   the A/B control sector {'PHSL', state, len, sum} -- KCtlSector, boot.cmd
#   P1    4 MiB, 60 MiB   FAT32, bootable: boot.scr + symbian.img = slot A, the golden image
#   P2    1088 MiB, 9 GiB raw (type 0xDA): slot B -- its first 1 GiB = the image, written over USB by phlink
#         (KSlotBSector = 0x220000, boot.cmd); the next 8 GiB = the arm64 image's own C: (raw, A64SD_C_START 0x420000)
#   P3    10304 MiB, 8 GiB  FAT32 "C:" of the 32-bit images (formatted by the first boot; EFAT32.FSY; found through the MBR)
#   P4    18496 MiB, rest  "E:" (FAT32 type, size 0 = to the end of the card: the first boot sizes it from the card and formats it)
#   (64..1088 MiB is unused: the 1 GiB C: of the layout before 2026-12-02. Every C: is 8 GiB, each image has 1 GiB.)
# The image holds only the front of the card (U-Boot .. slot B), under 5 GiB for balenaEtcher (sd_layout.py).
# Output: .pinephone-build/phorepoc-pinephone-sd.img. The U-Boot binary is cached in .pinephone-build/uboot/.
#
# RELEASE=1 (the release workflow): the card a user writes. The image ($O/symbian.img) goes into slot B with the
# control sector INSTALLED, which boot.cmd boots every time; P1 holds only boot.scr (no golden image). The U-Boot
# source package (Debian's, the exact version embedded: GPL-2.0) is put next to the image for the release.
# RELEASE=dev (the release workflow's development card): the layout of a development phone -- the golden image
# ($O/golden.img) in P1 as slot A, the image in slot B INSTALLED, so the card boots it; the first upload (phe device
# push) arms slot B one-shot as on any development card. The U-Boot source goes next to it as for RELEASE=1.
O=${O:-.pinephone-build}
PY=python3; python3 -c "" 2>/dev/null || PY=py         # (Windows: python3 may be the Store stub)
if [ "${RELEASE:-0}" = 1 ]; then
	[ -f "$O/symbian.img" ] && [ -f "$O/boot.scr" ] || { echo "no $O/symbian.img + boot.scr: run make_pinephone_image.sh first"; exit 1; }
	cp -f "$O/symbian.img" "$O/slotb.img"
elif [ "${RELEASE:-0}" = dev ]; then
	[ -f "$O/symbian.img" ] && [ -f "$O/golden.img" ] && [ -f "$O/boot.scr" ] || { echo "RELEASE=dev needs $O/symbian.img, golden.img and boot.scr"; exit 1; }
	cp -f "$O/symbian.img" "$O/slotb.img"
else
	# slot A = $O/golden.img (the text-shell ROM: build it, then cp symbian.img golden.img) -- symbian.img is slot B's
	[ -f "$O/golden.img" ] && [ -f "$O/boot.scr" ] || { echo "build the golden ROM, then cp $O/symbian.img $O/golden.img"; exit 1; }
	rm -f "$O/slotb.img"
fi
mkdir -p "$O/uboot"
OW=$(cd "$O" && (pwd -W 2>/dev/null || pwd))      # the output folder as docker sees it (any path)
# a production card carries phorepoc.ini on P1 (the first-boot settings, read once by boot.cmd + the kernel; a commented
# template = the defaults); a dev card has none
if [ "${PHOREPOC_CARD_LAYOUT:-dev}" = production ]; then cp -f "$(dirname "$0")/phorepoc.ini" "$O/phorepoc.ini"; else rm -f "$O/phorepoc.ini"; fi
MSYS_NO_PATHCONV=1 docker run --rm -e RELEASE="${RELEASE:-0}" -v "$OW:/o" debian:trixie bash -c '
  set -e
  export DEBIAN_FRONTEND=noninteractive
  dpkg --add-architecture arm64
  sed -i "s/^Types: deb$/Types: deb deb-src/" /etc/apt/sources.list.d/debian.sources
  apt-get update -qq >/dev/null
  apt-get install -y -qq dosfstools mtools fdisk dpkg-dev >/dev/null
  if [ ! -f /o/uboot/u-boot-sunxi-with-spl.bin ]; then
    cd /tmp && apt-get download -qq u-boot-sunxi:arm64 >/dev/null && dpkg-deb -x u-boot-sunxi_*.deb x
    cp x/usr/lib/u-boot/pinephone/u-boot-sunxi-with-spl.bin /o/uboot/
    ls u-boot-sunxi_*.deb > /o/uboot/VERSION
  fi
  if [ "$RELEASE" != 0 ] && ! ls /o/uboot/u-boot-source-*.tar >/dev/null 2>&1; then
    # the source of exactly the binary above (u-boot-sunxi is built from the u-boot source package)
    v=$(sed -n "s/^u-boot-sunxi_\(.*\)_arm64\.deb$/\1/p" /o/uboot/VERSION)
    mkdir -p /tmp/src && cd /tmp/src && apt-get source -qq --download-only "u-boot=$v" >/dev/null
    # the same bytes on every run: the 32-bit and the arm64 release job both upload this file, and the checksum list has one line for it
    tar --sort=name --mtime=@0 --owner=0 --group=0 --numeric-owner -cf "/o/uboot/u-boot-source-$v.tar" -C /tmp/src .
  fi
  # P1 as a FAT32 file system (C: and E: are formatted by the first boot on the phone: the image stays < 5 GiB, sd_layout.py)
  truncate -s 60M /tmp/p1.img; mkfs.vfat -F 32 -n PHOREPOC /tmp/p1.img >/dev/null
  mcopy -i /tmp/p1.img /o/boot.scr ::boot.scr
  [ "$RELEASE" = 1 ] || mcopy -i /tmp/p1.img /o/golden.img ::symbian.img
  [ -f /o/phorepoc.ini ] && mcopy -i /tmp/p1.img /o/phorepoc.ini ::phorepoc.ini
  cp /tmp/p1.img /o/p1.part
  mdir -i /tmp/p1.img :: | grep -i "scr\|img"
'
# the MBR + assembly on the host (sfdisk refuses partitions past the end of a 2 GiB-short image file)
"$PY" tools/phorepoc-arm/sd_layout.py "$O" || exit 1
rm -f "$O/p1.part" "$O/slotb.img"
echo "make_pinephone_sd: $O/phorepoc-pinephone-sd.img (U-Boot: $(cat "$O/uboot/VERSION"))"
