## Which file to flash

| File | What it is |
|---|---|
| `phorepoc-pinephone-user-sdcard.img.gz` | **The card to flash** (32-bit Phorepoc OS). A recovery system, Phorepoc OS, one C: drive and E: for the rest of the card. Needs a microSD card of **16 GB or more**. |
| `phorepoc-pinephone-arm64-armv8.0a-user-sdcard.img.gz` | The same for the 64-bit system (no recovery system yet). 16 GB or more. |
| `phorepoc-pinephone-dev-sdcard.img.gz`, `...-arm64-armv8.0a-dev-sdcard.img.gz` | Development and testing cards: room for the 32-bit and the 64-bit system side by side. **32 GB or more.** |
| `phorepoc-pinephone-update.img.gz`, `...-arm64-armv8.0a-update.img.gz` | The system image alone, to push to a development card over USB (below). |

## A new card

1. Flash the `-user-sdcard` file to a microSD card. Any card writer works:
   [Raspberry Pi Imager](https://www.raspberrypi.com/software/) ("Use custom"), [Rufus](https://rufus.ie) (Windows) or
   [balenaEtcher](https://etcher.balena.io). balenaEtcher failed partway on some computers with the earlier `.img.xz`
   images; if it fails with this `.img.gz`, unpack it first (7-Zip, or `gzip -d`) and flash the `.img`.
2. Optional, before the first boot: edit `phorepoc.ini` on the card (below).
3. Put the card in and switch the phone on. The first boot creates the C: and E: drives, so it takes a little longer.

Take the card out and the phone boots its own system again.

## phorepoc.ini: drive sizes on the first boot

After flashing, a PC shows the card's small first partition (label `PHOREPOC`). Its `phorepoc.ini` is read **once, on
the card's first boot**; changing it later has no effect. Without changes (every line starts with `#`) the defaults
apply. Remove the `#` from a line to use it:

```ini
# C: size in MiB (default 8191, about 8 GB)
c_size_mib=4000
# E: = the rest of the card (default), or none
e=rest
```

- `c_size_mib`: the size of C: (apps and data) in MiB. It is limited to what the card holds.
- `e`: `rest` gives the remaining space to E: (mass memory), `none` leaves it unused.

The file is read on `-user` cards only.

## Updating a development card

With the phone on USB and the [pdk](https://github.com/Phorepoc/pdk)'s PhoneLab service running:

```sh
gzip -d phorepoc-pinephone-update.img.gz
phe device push phorepoc-pinephone-update.img -w "Idle: ready"
```

The image goes into the card's test slot and boots once. If that boot fails, the phone is back on the fallback system at
the next restart.

## If the phone does not boot

Every boot leaves logs on the card's first partition: `phorepoc-boot.txt`, `phorepoc-log-a.txt` and
`phorepoc-log-b.txt`. Please attach them to an issue; the repository's README explains how to read them.
