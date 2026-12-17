## Release Files

| File | Description | Minimum Card Size |
|---|---|---|
| `phorepoc-pinephone-user-sdcard.img.gz` | Standard 32-bit image. Includes Phorepoc OS, a recovery system, a C: drive, and an E: drive using the remaining space. | 16 GB |
| `phorepoc-pinephone-arm64-armv8.0a-user-sdcard.img.gz` | Standard 64-bit image. Includes the same partition layout as the 32-bit image, without a recovery system. (Added to the release once its build completes.) | 16 GB |
| `phorepoc-pinephone-dev-sdcard.img.gz` | 32-bit development image. Includes a fallback system and a test slot for booting images pushed over USB. | 32 GB |
| `phorepoc-pinephone-arm64-armv8.0a-dev-sdcard.img.gz` | 64-bit development image. Includes the same fallback and test slot layout as the 32-bit dev image. | 32 GB |
| `phorepoc-pinephone-update.img.gz` | 32-bit standalone update. System image only, designed to be pushed to a development card over USB. | N/A |
| `phorepoc-pinephone-arm64-armv8.0a-update.img.gz` | 64-bit standalone update. System image only, designed to be pushed to a development card over USB. | N/A |

## Installation

1. **Flash the image:** Write the `-user-sdcard` file to a microSD card using [Raspberry Pi Imager](https://www.raspberrypi.com/software/) (Use custom), [Rufus](https://rufus.ie) (Windows), or [balenaEtcher](https://etcher.balena.io).
   - Note: If balenaEtcher stalls partway through, extract the archive first using 7-Zip or `gzip -d`, then flash the resulting `.img` file directly.
2. **Configure (optional):** Before booting for the first time, you can customize partition sizes by editing `phorepoc.ini` on the card (see details below).
3. **Boot the phone:** Insert the microSD card into the PinePhone and power it on. The initial boot will take slightly longer while it sets up the C: and E: partitions.

To return to your phone's internal operating system, simply power down the device and remove the microSD card.

## Configuration (phorepoc.ini)

The card's first partition (labeled `PHOREPOC`, which mounts automatically on a PC) contains [`phorepoc.ini`](https://github.com/Phorepoc/adaptation-pinephone/blob/main/os/tools/phorepoc-arm/phorepoc.ini). Phorepoc OS reads this file once during the card's initial boot—any edits made afterward are ignored. Development cards ignore this file entirely.

By default, every line is commented out with a `#`. Remove the `#` to override the default settings:

```ini
# Phorepoc: read ONCE, on the card's first boot
# C: size in MiB (default 8191)
#c_size_mib=8191
# E: = the rest of the card, or none
#e=rest
```

- `c_size_mib`: Sets the size of the C: drive (used for apps and user data) in MiB, up to the capacity of your microSD card.
- `e`: Set to `rest` to allocate all remaining card space to the E: drive (mass storage), or `none` to leave the remaining space unallocated.

## Updating a Development Card

Connect the phone via USB with the [PDK](https://github.com/Phorepoc/pdk)'s PhoneLab service running, then unpack and push the update image:

```bash
gzip -d phorepoc-pinephone-update.img.gz
phe device push phorepoc-pinephone-update.img -w "Idle: ready"
```

The pushed image will boot once from the test slot. If the boot fails, restarting the phone automatically reverts it to the fallback system.

## Troubleshooting Boot Failures

Every boot attempt writes logs to the card's first partition (`PHOREPOC`):

- `phorepoc-boot.txt`
- `phorepoc-log-a.txt`
- `phorepoc-log-b.txt`

If the phone fails to boot, convert the two binary log files (`-a` and `-b`) into readable text using [`decode_boot_logs.py`](https://github.com/Phorepoc/adaptation-pinephone/blob/main/os/tools/phorepoc-arm/decode_boot_logs.py) and attach the output alongside `phorepoc-boot.txt` when [filing an issue](https://github.com/Phorepoc/adaptation-pinephone/issues/new).
