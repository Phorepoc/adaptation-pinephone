# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

"""decode_boot_logs.py -- turn the PinePhone card's boot logs into plain text.

On every boot, boot.scr copies the kernel's SD log of the previous slot A / slot B boot to the card's FAT partition
as phorepoc-log-a.txt / phorepoc-log-b.txt, and writes its own steps to phorepoc-boot.txt. The two log files are raw
sector copies, not text: a 512-byte header sector ("PHORELOG tot=<bytes> stage=<n> flush=<n> ring"), then the log
text. The 32-bit kernel keeps the text in a 128 KB ring (byte p in sector 1 + (p / 512) % 256), so a long log is
rotated; the 64-bit kernel writes it in order. Unused sectors are zero bytes, which Notepad shows as garbage.

This writes <name>.decoded.txt next to each file: the log in order, zero bytes removed, Windows line ends.

Usage (Python 3, no other packages):
    python decode_boot_logs.py E:\\                  the card's FAT partition (any OS: its mount point)
    python decode_boot_logs.py phorepoc-log-b.txt    one or more files
"""

import os
import sys

SECTOR = 512
RING = 0x20000          # the 32-bit kernel's ring (a64_glue.cpp KSdLogMax)
STAGES = {1: "the kernel started, nothing flushed yet", 9: "a complete log"}   # else: the boot milestone reached
NAMES = ("phorepoc-boot.txt", "phorepoc-log-a.txt", "phorepoc-log-b.txt")


def header(raw):
    """(total bytes, stage, flushes) from the header sector, or None if it is not a Phorepoc log."""
    line = raw[:SECTOR].split(b"\n", 1)[0].decode("ascii", "replace")
    if not line.startswith("PHORELOG "):
        return None
    fields = dict(f.split("=", 1) for f in line.split()[1:] if "=" in f)
    try:
        return int(fields["tot"], 16), int(fields["stage"], 16), int(fields["flush"], 16)
    except (KeyError, ValueError):
        return None


def text_of(raw, total):
    """The log bytes in order, and the layout found ('in order' / 'ring')."""
    body = raw[SECTOR:]
    if total <= RING or total <= len(body) and any(body[RING:min(total, len(body))]):
        # it fits the ring without wrapping, or the 64-bit kernel's linear layout (text beyond the ring's end)
        return body[:min(total, len(body))], "in order"
    out = bytearray()
    for p in range(total - RING, total):          # the ring holds the last RING bytes
        i = (p // SECTOR) % (RING // SECTOR) * SECTOR + p % SECTOR
        if i < len(body):
            out.append(body[i])
    return bytes(out), "ring, unrotated"


def decode(path):
    raw = open(path, "rb").read()
    name = os.path.basename(path)
    h = header(raw)
    if h is None:
        text = raw.replace(b"\0", b"").decode("utf-8", "replace")
        summary = "%s: plain text (%d bytes)" % (name, len(raw))
    else:
        total, stage, flushes = h
        body, layout = text_of(raw, total)
        text = body.replace(b"\0", b"").decode("utf-8", "replace")
        if total > RING and layout != "in order":
            text = "[... the oldest %d bytes were overwritten in the ring; the line below may start mid-way ...]\n" % (
                total - RING) + text
        summary = "%s: %d bytes logged, stage 0x%x (%s), %d flushes, %s" % (
            name, total, stage, STAGES.get(stage, "boot milestone"), flushes, layout)
    lines = text.replace("\r\n", "\n").replace("\r", "\n").split("\n")
    out = os.path.splitext(path)[0] + ".decoded.txt"
    with open(out, "w", encoding="utf-8", newline="\r\n") as f:
        f.write("# " + summary + "\n# decoded by decode_boot_logs.py\n\n")
        f.write("\n".join(l.rstrip() for l in lines).strip("\n") + "\n")
    print(summary + "\n  -> " + out)


def main(args):
    if not args:
        print(__doc__)
        return 2
    files = []
    for a in args:
        if os.path.isdir(a):
            files += [os.path.join(a, n) for n in NAMES if os.path.isfile(os.path.join(a, n))]
        else:
            files.append(a)
    if not files:
        print("no phorepoc-*.txt boot logs found in: " + " ".join(args))
        return 1
    for f in files:
        decode(f)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
