# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

"""sd_layout.py <dir> -- assemble the PinePhone SD-card image (make_pinephone_sd.sh calls it; layout there).

Reads <dir>/uboot/u-boot-sunxi-with-spl.bin, <dir>/p1.part (P1 FAT32, golden) and <dir>/c.head (the front of C:'s
pre-formatted 8 GiB FAT32), writes <dir>/phorepoc-pinephone-sd.img with a hand-made MBR: partition entries may point
past the end of the image file (slot B, D:), which sfdisk refuses for a file. Partition NUMBERS (MBR entry order):
P1 golden, P2 slot B, P3 C:, P4 D:. Sector numbers are shared with a64_glue.cpp and boot.cmd -- keep in step.
"""
import os
import struct
import sys

MIB = 2048                        # sectors per MiB
P1 = (4 * MIB, 60 * MIB)          # golden (slot A): FAT32 LBA, bootable
# 2026-12-02 (user): every C: 8 GiB, each image its own 1 GiB. Slot B stays at 0x220000 (boot.cmd, both kernels'
# slot writers, PhoneLab); 64..1088 MiB is left unused (the old 1 GiB C:).
IMAGE_B = 1024 * MIB              # slot B's image area (the 32-bit KSlotBMax, the arm64 KA64SlotBEnd = A64SD_C_START)
# Each C: is 8 GiB less 1 MiB: the 2010 NVMemory driver checks its size in 32 bits (sectors << 9), so a partition of
# exactly 4 or 8 GiB reads as 0 and faults the kernel at boot (adaptation-a64 fix/sdblk-8g); 8191 MiB boots every kernel.
C_SIZE = 8191 * MIB
C64 = (1088 * MIB + IMAGE_B, C_SIZE)   # the arm64 image's own C: (raw, inside P2 after the image area; board.env
                                       # arm64 A64SD_C_START 0x420000 / A64SD_C_SECTORS 0xFFF800)
SLOT_B = (1088 * MIB, IMAGE_B + 8192 * MIB)   # (the arm64 C:'s last MiB stays unused)    # P2 = slot B (raw; 0x220000) -- KSlotBSector: image area + the arm64 C:
C = (SLOT_B[0] + SLOT_B[1], C_SIZE)    # P3 = the 32-bit C: (FAT32 LBA, 0x0C), found through the MBR
CTL = 6144                        # the A/B control sector (a64_glue.cpp KCtlSector, boot.cmd 0x1800)
D = (C[0] + 8192 * MIB, 0)              # P4 = D:/E: (size 0 = to the end of the card; the phone grows it)
assert SLOT_B[0] == 0x220000 and C64[0] == 0x420000 and C64[1] == 0xFFF800


def entry(boot, ptype, start, size):
    # CHS fields = the LBA-only "unused" marker (0xFE 0xFF 0xFF); everything reads the LBA fields
    return struct.pack("<B3sB3sII", 0x80 if boot else 0, b"\xfe\xff\xff", ptype, b"\xfe\xff\xff", start, size)


def main():
    d = sys.argv[1]
    spl = open(os.path.join(d, "uboot", "u-boot-sunxi-with-spl.bin"), "rb").read()
    p1 = open(os.path.join(d, "p1.part"), "rb").read()
    assert len(p1) <= P1[1] * 512, "P1 image larger than its partition"
    assert 8192 + len(spl) <= 4096 * 512, "U-Boot would overlap the SD log at sector 4096"
    img = bytearray((P1[0] + P1[1]) * 512)          # the front of the card (MBR .. P1); the rest is placed by seek
    # MBR: entries in partition-number order, physical order differs (P1, slot B, C:, D:)
    mbr = (entry(True, 0x0C, *P1) + entry(False, 0xDA, *SLOT_B) + entry(False, 0x0C, *C) + entry(False, 0x0C, *D))
    img[446:446 + 64] = mbr
    img[510:512] = b"\x55\xaa"
    img[440:444] = struct.pack("<I", 0x50485350)   # disk signature 'PSHP'
    img[8192:8192 + len(spl)] = spl
    img[P1[0] * 512:P1[0] * 512 + len(p1)] = p1
    # a release card: the image in slot B + the control sector {'PHSL', INSTALLED (3), len, word sum} (a64_glue.cpp
    # KCtlSector; boot.cmd boots an INSTALLED slot B every time). The image file then runs to the end of the image.
    slotb = os.path.join(d, "slotb.img")
    sb = b""
    if os.path.exists(slotb):
        sb = open(slotb, "rb").read()
        assert len(sb) <= IMAGE_B * 512, "image larger than slot B's image area"
        words = len(sb) // 4
        total = sum(struct.unpack_from("<%dI" % words, sb)) & 0xFFFFFFFF
        # + 'FRSH': a new card -- its first boot clears the 32-bit C:'s first sectors (boot.cmd), so ESTART formats
        # a fresh C: (the image no longer carries C:'s FAT: it must stay below 5 GiB, see below)
        img[CTL * 512:CTL * 512 + 20] = struct.pack("<IIIII", 0x4C534850, 3, len(sb), total, 0x48535246)
    out = os.path.join(d, "phorepoc-pinephone-sd.img")
    with open(out, "wb") as f:
        f.write(img)
        if sb:
            f.seek(SLOT_B[0] * 512)                   # (the gaps stay holes: a sparse file, small once compressed)
            f.write(sb)
        # the arm64 C: starts empty: its first sectors are written as zeros, so no file system an older layout left
        # there (the old E: began at this very sector) is mounted (ESTART formats an unreadable C:)
        f.seek(C64[0] * 512)
        f.write(bytes(8 << 20))
        size = f.tell()
    # balenaEtcher decompresses a compressed image to a temporary file first only when it is under 5 GiB
    # (etcher-sdk decompressThenFlash: imageSize < min(free / 2, 5 GiB)); a larger one is decoded while it is
    # written, the path that dropped 2 MiB at 2 MiB of the 10.1 GiB v0.17.10 card (balena-io/etcher #4396, #4064).
    # So the image ends after the arm64 C:'s blanking; C: (P3) and E: (P4) are formatted by the phone (ESTART).
    assert size < 5 << 30, "card image %d MiB: balenaEtcher needs < 5 GiB" % (size >> 20)
    print(f"sd_layout: {out} ({size >> 20} MiB{', slot B = the installed image' if sb else ''}): P1 @{P1[0]} +{P1[1]}, P2 slot B @{SLOT_B[0]:#x} +{SLOT_B[1]} (arm64 C: @{C64[0]:#x} +{C64[1]:#x}), "
          f"P3 C: @{C[0]} +{C[1]}, P4 D: @{D[0]} (to the end of the card)")


if __name__ == "__main__":
    main()
