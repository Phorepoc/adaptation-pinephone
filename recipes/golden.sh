#!/usr/bin/env bash
# Copyright The Phorepoc Authors
# SPDX-License-Identifier: EPL-2.0 OR GPL-2.0-or-later

# recipes/golden.sh -- the golden image ("phe image recipe golden -b pinephone", after "phe image recipe image"): slot A
# of a development card, the text-shell ROM the phone falls back to when a slot B boot fails, and from which an image
# can always be uploaded again (the kernel's USB receiver). Built from the tree recipes/image.sh assembled.
# Output: <build>/pinephone/golden.img
set -eu
PHOREPOC_BUILD="${PHOREPOC_BUILD:?run it with phe image recipe golden -b <board>}"
V="$PHOREPOC_BUILD/arm/kview"; OUT="$PHOREPOC_BUILD/pinephone"
[ -f "$V/tools/kernel/build_ekern_rom.sh" ] || { echo "no $V: run phe image recipe image -b pinephone first" >&2; exit 1; }
[ -f "$OUT/symbian.img" ] || { echo "no $OUT/symbian.img: run phe image recipe image -b pinephone first" >&2; exit 1; }
# what recipes/image.sh hands its kernel build: the generated executive headers (genexec), the view and its py shim
KINC="$PHOREPOC_BUILD/arm/kinc"
[ -f "$KINC/kernel/exec_kernel.h" ] || { echo "no $KINC/kernel/exec_kernel.h: run phe image recipe image -b pinephone first" >&2; exit 1; }
export PHOREPOC_KINC="$KINC" KVIEW="$V" PATH="$V/bin:$PATH"
# the text-shell ROM's own programs (build_ekern_rom.sh SECONDARY=efile without PHOREPOC=1): the text ESTART (the
# release's estart, not the SSM ROM's e32strt) built here, the rest from the ARM component build
A="$PHOREPOC_BUILD/arm"; PDK="${PHOREPOC_PDK:?run it with phe image recipe golden -b <board>}"
python3 "$PDK/tools/emitter/build_estart_exe.py" "$A/device/estart.exe" > "$OUT/golden-estart.log" 2>&1 \
  || { echo "build_estart_exe failed:"; tail -5 "$OUT/golden-estart.log"; exit 1; }
ln -sf "$A/device/estart.exe" "$V/emitter/estart.exe"
# the recovery terminals (PhoneLab's Terminal panel reaches phettyd through phfs): phettyd + pheshell, and zsh with
# the Open C stack and everything it imports (the ROM prelink names a missing import; the list is that closure)
export GOLDEN_EXTRA="phettyd.exe pheshell.exe centralrepository.dll zsh.exe libc.dll backend.dll libm.dll libdl.dll libpthread.dll charconv.dll esock.dll tzclient.dll commdb.dll c32.dll bluetooth.dll insock.dll rpipe.dll ecom.dll c32root.dll commsfw.dll netmeta.dll esockmessagesimpl.dll esock_api_ext.dll estor.dll commsdat.dll shimnotifiercli.dll btdevice.dll eirclient.dll hciserverclient.dll ecompatchdata.dll nodemessages.dll virtualconstructors.dll responsemsg.dll netinterfaces.dll esocksvr.dll dial.dll mbufmgr.dll netsm.dll meshmachine.dll factories.dll serverden.dll commsbufs.dll stdioserver.exe ls.exe cat.exe head.exe tail.exe cp.exe mv.exe rm.exe mkdir.exe rmdir.exe wc.exe grep.exe sort.exe uniq.exe cut.exe tr.exe touch.exe du.exe tee.exe sed.exe find.exe basename.exe dirname.exe env.exe sleep.exe date.exe od.exe cmp.exe seq.exe nl.exe rev.exe xargs.exe which.exe chmod.exe ln.exe md5sum.exe sha256sum.exe cksum.exe split.exe paste.exe fold.exe strings.exe expr.exe echo.exe printf.exe true.exe false.exe pwd.exe yes.exe ps.exe kill.exe uname.exe hostname.exe clear.exe printenv.exe df.exe free.exe uptime.exe settime.exe reboot.exe base64.exe hexdump.exe stat.exe more.exe gzip.exe gunzip.exe zcat.exe diff.exe less.exe file.exe awk.exe vim.exe vi.exe top.exe mount.exe libz.dll libzcore.dll tar.exe dd.exe ed.exe readlink.exe mktemp.exe tty.exe test.exe whoami.exe logname.exe comm.exe join.exe cal.exe expand.exe unexpand.exe sha1sum.exe sha512sum.exe sync.exe unlink.exe uuencode.exe uudecode.exe sponge.exe tsort.exe cols.exe time.exe"
for f in elocal.fsy ewsrv.exe edisp.dll ekdata.dll econs.dll eshell.exe elocl_lan.001 elocl_reg.826 elocl_col.001 phfs.exe efat32.fsy ektran.dll domaincli.dll $GOLDEN_EXTRA ls.exe cat.exe head.exe tail.exe cp.exe mv.exe rm.exe mkdir.exe rmdir.exe wc.exe grep.exe sort.exe uniq.exe cut.exe tr.exe touch.exe du.exe tee.exe sed.exe find.exe basename.exe dirname.exe env.exe sleep.exe date.exe od.exe cmp.exe seq.exe nl.exe rev.exe xargs.exe which.exe chmod.exe ln.exe md5sum.exe sha256sum.exe cksum.exe split.exe paste.exe fold.exe strings.exe expr.exe echo.exe printf.exe true.exe false.exe pwd.exe yes.exe; do
  [ -f "$A/img/$f" ] || { echo "no $A/img/$f: build the ARM components first" >&2; exit 1; }
  ln -sf "$A/img/$f" "$V/emitter/$f"
done
# the image recipe's outputs share the packager's folder: keep them, build the golden ROM, put them back
keep=$(mktemp -d)
for f in symbian.img symbian.img.map boot.scr; do [ -f "$V/.pinephone-build/$f" ] && cp -f "$V/.pinephone-build/$f" "$keep/"; done
# without SECONDARY=efile the ROM silently drops ESHELL/EWSRV. ROM_STABLE=0: the compact sequential layout -- the image's
# placement map (rom.placement.json) would put these few files at the full ROM's addresses (a 190 MB golden that does not
# fit the card's 60 MB boot partition) and would be overwritten with the golden's slots. MODEM=0: the fallback slot stays
# the plain text-shell ROM whatever test variant (build_env) the image is
# PH_FB_CACHED=0: the text shell draws straight into the legacy video RAM, which the display engine scans out; the
# cached mapping (link_ekern.sh's a64 default, meant for NGA images whose compositor reads it) left stale dirty lines
# on the panel (corruption when dragging the ESHELL window; a screenshot's read evicted them and "fixed" the panel)
( cd "$V" && PH_FB_CACHED=0 MODEM=0 PACKAGE=tools/phorepoc-arm/make_pinephone_image.sh BOARD=a64 SMP=1 MMODEL=flexible SECONDARY=efile ROM_STABLE=0 \
    bash tools/kernel/build_ekern_rom.sh ) > "$OUT/golden.log" 2>&1 \
  || { echo "GOLDEN FAILED:"; tail -20 "$OUT/golden.log"; exit 1; }
cp -f "$V/.pinephone-build/symbian.img" "$OUT/golden.img"; cp -f "$V/.pinephone-build/symbian.img.map" "$OUT/golden.img.map"
cp -f "$keep"/* "$V/.pinephone-build/"; rm -rf "$keep"
echo "golden image: $(ls -l "$OUT/golden.img" | awk '{print $5}') bytes -> $OUT/golden.img"
