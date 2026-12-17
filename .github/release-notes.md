These are development images: a card that always has a safe fallback, and an image to push to it.

## A new card

1. Flash `phorepoc-pinephone-sdcard.img.gz` to a microSD card of 32 GB or more.
   Any card writer works: [Raspberry Pi Imager](https://www.raspberrypi.com/software/) ("Use custom"),
   [Rufus](https://rufus.ie) (Windows) or [balenaEtcher](https://etcher.balena.io). Note: balenaEtcher failed partway
   on some computers with the earlier `.img.xz` images; if it fails with this `.img.gz`, unpack it first (7-Zip, or
   `gzip -d` / `gunzip`) and flash the `.img`.
2. Put the card in and switch the phone on.

The card boots Phorepoc. It also holds a small fallback system (the golden image): if a pushed image fails to boot, the
phone falls back to it, and you can push again from there. Take the card out and the phone boots its own system again.

## Updating a card

With the phone on USB and the [pdk](https://github.com/Phorepoc/pdk)'s PhoneLab service running:

```sh
gzip -d phorepoc-pinephone-update.img.gz
phe device push phorepoc-pinephone-update.img -w "Idle: ready"
```

The image goes into the card's test slot and boots once. If that boot fails, the phone is back on the golden image at
the next restart.
