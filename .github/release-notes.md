## Which file to flash

| File | What it is | Card |
|---|---|---|
| `phorepoc-pinephone-user-sdcard.img.gz` | **The card to flash.** Phorepoc OS (32-bit), a recovery system, one C: drive and E: on the rest of the card. | 16 GB or more |
| `phorepoc-pinephone-arm64-armv8.0a-user-sdcard.img.gz` | The same with the 64-bit system (no recovery system yet). Added to the release when its build finishes. | 16 GB or more |
| `phorepoc-pinephone-dev-sdcard.img.gz` | A development card: a fallback system plus a test slot that images pushed over USB boot from. | 32 GB or more |
| `phorepoc-pinephone-arm64-armv8.0a-dev-sdcard.img.gz` | The development card with the 64-bit system. | 32 GB or more |
| `phorepoc-pinephone-update.img.gz` | The 32-bit system image alone, to push to a development card over USB. | |
| `phorepoc-pinephone-arm64-armv8.0a-update.img.gz` | The 64-bit system image alone, to push to a development card over USB. | |

## Installing

1. Flash the `-user-sdcard` file to a microSD card with [Raspberry Pi Imager](https://www.raspberrypi.com/software/) ("Use custom"), [Rufus](https://rufus.ie) (Windows) or [balenaEtcher](https://etcher.balena.io). If balenaEtcher stops partway, unpack the file first (7-Zip, or `gzip -d`) and flash the `.img`.
2. Optional, before the first boot: edit `phorepoc.ini` on the card (below).
3. Put the card in the phone and switch it on. The first boot sets up C: and E:, so it takes a little longer.

Take the card out and the phone boots its own system again.

## phorepoc.ini

The card's first partition (label `PHOREPOC`, the one a PC shows) holds [`phorepoc.ini`](https://github.com/Phorepoc/adaptation-pinephone/blob/main/os/tools/phorepoc-arm/phorepoc.ini). Phorepoc OS reads it once, on the card's first boot; later changes have no effect. Every line starts with `#`, so the defaults apply until a `#` is removed:

```ini
# Phorepoc: read ONCE, on the card's first boot
# C: size in MiB (default 8191)
#c_size_mib=8191
# E: = the rest of the card, or none
#e=rest
```

- `c_size_mib`: the size of C: (apps and data), in MiB. It is limited to what the card holds.
- `e`: `rest` gives the rest of the card to E: (mass memory); `none` leaves it unused.

Development cards ignore the file.

## Updating a development card

With the phone on USB and the [pdk](https://github.com/Phorepoc/pdk)'s PhoneLab service running:

```sh
gzip -d phorepoc-pinephone-update.img.gz
phe device push phorepoc-pinephone-update.img -w "Idle: ready"
```

The image boots once from the test slot. If that boot fails, the phone is back on the fallback system at the next restart.

## If the phone does not boot

Every boot leaves logs on the card's first partition: `phorepoc-boot.txt`, `phorepoc-log-a.txt` and `phorepoc-log-b.txt`. Turn the two log files into text with [`decode_boot_logs.py`](https://github.com/Phorepoc/adaptation-pinephone/blob/main/os/tools/phorepoc-arm/decode_boot_logs.py) and attach the results to an [issue](https://github.com/Phorepoc/adaptation-pinephone/issues).
