## Which file do I need?

Most people want **`phorepoc-pinephone-user-sdcard.img.gz`**. Flash it to a microSD card of 16 GB or more, put the card in the phone and switch it on.

| File | Use it for | Card size |
|---|---|---|
| `phorepoc-pinephone-user-sdcard.img.gz` | Running Phorepoc OS (32-bit). Includes a recovery system. | 16 GB or more |
| `phorepoc-pinephone-arm64-armv8.0a-user-sdcard.img.gz` | Running the 64-bit version. It has no recovery system yet. | 16 GB or more |
| `phorepoc-pinephone-dev-sdcard.img.gz` | Development and testing (32-bit). | 32 GB or more |
| `phorepoc-pinephone-arm64-armv8.0a-dev-sdcard.img.gz` | Development and testing (64-bit). | 32 GB or more |
| `phorepoc-pinephone-update.img.gz` | Updating a 32-bit development card over USB. | — |
| `phorepoc-pinephone-arm64-armv8.0a-update.img.gz` | Updating a 64-bit development card over USB. | — |

The 64-bit files are added to this page a little after the 32-bit ones, once their build has finished.

## Installing

1. Write the file to a microSD card with [Raspberry Pi Imager](https://www.raspberrypi.com/software/) (choose "Use custom"), [Rufus](https://rufus.ie) or [balenaEtcher](https://etcher.balena.io). If balenaEtcher stops partway through, unpack the file first with 7-Zip or `gzip -d`, then write the `.img` file.
2. If you want to change the size of the C: drive, edit `phorepoc.ini` on the card now (see below).
3. Put the card in the phone and switch it on. The first start takes a little longer while the drives are set up.

To go back to the phone's own system, take the card out.

## Changing the drive sizes

When the card is in a computer, its small `PHOREPOC` partition contains [`phorepoc.ini`](https://github.com/Phorepoc/adaptation-pinephone/blob/main/os/tools/phorepoc-arm/phorepoc.ini):

```ini
# Phorepoc: read ONCE, on the card's first boot
# C: size in MiB (default 8191)
#c_size_mib=8191
# E: = the rest of the card, or none
#e=rest
```

To change a setting, remove the `#` at the start of its line and edit the value:

- `c_size_mib` sets the size of the C: drive, where apps and their data live. The default is about 8 GB.
- `e=rest` gives the rest of the card to the E: drive for your files. `e=none` leaves that space unused.

The file is only read the first time the card starts, so make your changes before then. Development cards ignore it.

## Updating a development card

Connect the phone over USB, start the PhoneLab service from the [pdk](https://github.com/Phorepoc/pdk), then run:

```sh
gzip -d phorepoc-pinephone-update.img.gz
phe device push phorepoc-pinephone-update.img -w "Idle: ready"
```

The new image starts once as a test. If it fails, the phone goes back to the previous system on the next restart.

## If the phone does not start

The card's `PHOREPOC` partition keeps logs of the last start: `phorepoc-boot.txt`, `phorepoc-log-a.txt` and `phorepoc-log-b.txt`. Convert the last two to text with [`decode_boot_logs.py`](https://github.com/Phorepoc/adaptation-pinephone/blob/main/os/tools/phorepoc-arm/decode_boot_logs.py), then attach all three to a [new issue](https://github.com/Phorepoc/adaptation-pinephone/issues/new).
