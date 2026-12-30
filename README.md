<p align="center">
  <img src=".github/readme/phone.png" width="760" alt="Phorepoc OS on a PinePhone: the home screen, the Menu, Applications and Calculator, in the built-in Haze theme">
</p>

<h1 align="center">Phorepoc OS for the PinePhone</h1>

<p align="center">
  <b>Phorepoc OS on the PINE64 PinePhone, straight from a microSD card.</b><br>
  The full interface with its own apps, graphics on the phone's GPU, Wi-Fi and sound. The phone's own system is never touched.
</p>

<p align="center">
  <a href="https://github.com/Phorepoc/adaptation-pinephone/releases/latest">Download</a> ·
  <a href="https://github.com/Phorepoc">Phorepoc</a> ·
  <a href="https://github.com/Phorepoc/adaptation-pc">PC and VirtualBox</a> ·
  <a href="https://github.com/Phorepoc/pdk">PDK and PhoneLab</a>
</p>

<p align="center">
  <a href="https://github.com/Phorepoc/adaptation-pinephone/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/Phorepoc/adaptation-pinephone?color=4591FF"></a>
  <img alt="Licence: EPL" src="https://img.shields.io/badge/licence-EPL--2.0%20%2F%20EPL--1.0-4591FF">
  <img alt="Device: PINE64 PinePhone" src="https://img.shields.io/badge/device-PINE64%20PinePhone-555">
  <img alt="Status: in development" src="https://img.shields.io/badge/status-in%20development-EF5500">
</p>

---

[Phorepoc OS](https://github.com/Phorepoc) is an open-source mobile operating system with its roots in Symbian, built from the source Nokia and the Symbian Foundation released in 2010. On the PinePhone it brings the Symbian^3 interface and its apps to a phone with a modern chip, drawn by the phone's GPU.

## Try it

1. Download `phorepoc-pinephone-user-sdcard.img.gz` from the [latest release](https://github.com/Phorepoc/adaptation-pinephone/releases/latest). For the 64-bit version, download `phorepoc-pinephone-arm64-armv8.0a-user-sdcard.img.gz` instead.
2. Write it to a microSD card of 16 GB or more with [Raspberry Pi Imager](https://www.raspberrypi.com/software/) (choose "Use custom"), [Rufus](https://rufus.ie) or [balenaEtcher](https://etcher.balena.io). If balenaEtcher stops partway through, unpack the file first with 7-Zip or `gzip -d`, then write the `.img` file.
3. Put the card in the phone and switch it on.

To go back to the phone's own system, take the card out.

To change the size of the C: drive, edit [`phorepoc.ini`](os/tools/phorepoc-arm/phorepoc.ini) on the card before its first start. The [release notes](https://github.com/Phorepoc/adaptation-pinephone/releases/latest) explain the settings.

The `-dev-sdcard` files are for development and need a 32 GB card. To update a development card, unpack the release's `phorepoc-pinephone-update.img.gz` and push it over USB with the [pdk](https://github.com/Phorepoc/pdk):

```sh
gzip -d phorepoc-pinephone-update.img.gz
phe device push phorepoc-pinephone-update.img -w "Idle: ready"
```

### If the phone does not start

The card's small `PHOREPOC` partition keeps logs of the last start: `phorepoc-boot.txt`, `phorepoc-log-a.txt` and `phorepoc-log-b.txt`. The last two are binary. Convert them to text with [`decode_boot_logs.py`](os/tools/phorepoc-arm/decode_boot_logs.py), which needs only Python 3:

```sh
python decode_boot_logs.py E:\
```

Replace `E:\` with wherever the partition is mounted. The script writes a `.decoded.txt` file next to each log. Attach them to a [new issue](https://github.com/Phorepoc/adaptation-pinephone/issues/new).

## What works

- **The interface.** The home screen, the menu and the built-in apps, with their transition effects, composed on the GPU (OpenGL ES through [Mesa](https://github.com/Phorepoc/mesa-symbian)).
- **The touch screen**, the power key and the volume keys.
- **Wi-Fi**, with modern TLS, so apps and the web work over today's internet.
- **Sound** through the speaker.
- **The cameras**: rear and front stills with the Camera app, installed as a SIS from [camera-a64](https://github.com/Phorepoc/camera-a64/releases/latest).
- **The motion sensors**, through Symbian's own sensor framework.
- **Apps and games** made for Symbian^3, installed from SIS files. The 64-bit image runs them through [SoP64](https://github.com/Phorepoc/SoP64).
- **The modem**: the phone registers with the network, shows its kind (2G to 4G) and asks for the PIN of the SIM card. Incoming calls, incoming text messages and mobile data work.
- **Virtual machines**, on the 64-bit image: Linux in a machine of its own, with a console, a screen, disks and a network.
- **The command line**: Terminal with zsh and about 100 Unix commands.

Tested with a simulated modem only so far: outgoing calls and messages, and multimedia messages. Not yet: the headphone jack and the camera flash.

## Building

The [pdk](https://github.com/Phorepoc/pdk) has the commands, from the source to the card image. With this repository, [adaptation-a64](https://github.com/Phorepoc/adaptation-a64) and [mesa-symbian](https://github.com/Phorepoc/mesa-symbian) checked out next to core and the pdk, `-b pinephone` picks them up by itself.

Every push to `main` builds the image on GitHub Actions, from the exact commits `board.lock` pins. When the commits ask for a release ([Conventional Commits](https://www.conventionalcommits.org): `feat`, `fix` or a breaking change), it is released under the next version.

<details>
<summary>What's in this repository</summary>

| Folder | What it holds |
|---|---|
| `os/board/` | The phone's settings, plus the Bluetooth and Wi-Fi configuration and firmware |
| `os/board/arm64/` | The 64-bit kernel's board layer: the board header, the boot marks, `board.env` |
| `os/src/` | The Bluetooth driver (`hctl_h5`, `initialisor_rtl`), Wi-Fi start-up, the phone's tests |
| `os/tools/phorepoc-arm/` | The scripts that make the card image |
| `recipes/` | The image and release recipes `phe` runs; `image-arm64.sh` makes the 64-bit slot B image |
| `board-arm64.conf` | The 64-bit board manifest (ISA `armv8.0-a`, the release asset name) |
| `registry/` | The components this repository adds |

The drivers for the phone's chip, the Allwinner A64, are in [adaptation-a64](https://github.com/Phorepoc/adaptation-a64). At build time `os/` is laid over core's `os/`, so the paths line up with core's.

</details>

## Licence

Phorepoc-authored files and modified Symbian files are EPL-2.0, with GPL-2.0-or-later as a Secondary License, and unmodified Symbian files remain EPL-1.0. The licence texts are in `LICENSES/`.

The Realtek firmware in `os/board/bt/fw/` and `wlan/fw/` comes from linux-firmware, and can be redistributed under the licence next to it.

Contributions are welcome under the same terms. Add your name to `AUTHORS` in your first pull request.

<sub>Phorepoc is an independent project, not affiliated with Nokia, the Symbian Foundation or PINE64.</sub>
