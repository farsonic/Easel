#!/bin/sh
# setup-dev.sh - set up a Linux development machine (Ubuntu 24.04, run as root) for the Bureau
# programs (Quill, Ledger, Easel, Folio, Dispatch) and Cornerstone: everything needed to build,
# test and package them, and to run them on emulated Amigas. The same file is in each of those
# repositories (tools/setup-dev.sh); see docs/DEVELOPMENT.md. After Riptide's tools/setup-dev.sh.
#
#   tools/setup-dev.sh                   packages, vbcc/vasm/vlink, NDK 3.2, MUI 3.8, AmiSSL 5 SDK
#   tools/setup-dev.sh --gcc             also bebbo's amiga-gcc (C++; Emu68Bench and the like)
#   tools/setup-dev.sh --copperline      also build the Copperline emulator (about 15 minutes)
#   tools/setup-dev.sh --os314 ROM ADFDIR [PrismRTG.lha]
#                                        also install AmigaOS 3.1.4 for the emulators
#                                        (tools/setup-os314.sh; your own ROM and disks)
#
# Where things go (the defaults every build.sh in these repositories expects):
#   /opt/amiga/vbcc          vbcc 0.9h, vasm, vlink and the m68k-amigaos target (ibaug.de's
#                            Linux bundle), with its Unix-host configs (config/aos68k ...)
#   /opt/amiga/ndk           NDK 3.2 (Aminet dev/misc/NDK3.2.lha): Include_H, the Roadshow
#                            netinclude (SANA+RoadshowTCP-IP), Autodocs
#   /opt/amiga/mui/include   MUI 3.8 developer headers (Aminet dev/mui/mui38dev.lha, its
#                            Developer/C/Include; may only be redistributed whole, so never
#                            committed: fetched here)
#   /opt/amiga/amissl        AmiSSL 5 SDK (Aminet util/libs/AmiSSL-v5-SDK.lha), Developer/
#   /opt/amiga/gcc           amiga-gcc (--gcc; franke.ms prebuilt)
#   COPPERLINE_DIR (/opt/copperline)  Copperline (--copperline), on PATH as copperline
#   apt   build tools, 32-bit gcc (-m32 test runs), OpenSSL, qpdf, poppler-utils, valgrind,
#         librsvg (Easel's SVG check), ImageMagick, lhasa (unpacks .lha), jlha-utils (writes
#         .lha: Ubuntu's lha is lhasa and only extracts), fs-uae, xvfb, xdotool
#   pip   amitools (vamos, xdftool) and the Python checks' libraries
#
# It is safe to run again: what is there already is kept. At the end it checks that vbcc makes an
# Amiga executable with the NDK and MUI headers, then writes /opt/amiga/READY.
#
# Network: archive.ubuntu.com (apt), pypi.org, www.ibaug.de, aminet.net; franke.ms (--gcc);
# github.com and crates.io (--copperline). In a Claude Code cloud session these must be allowed
# by the environment's network settings; this script can be the environment's setup script.
# Downloads are unpacked each into its own directory under $WORK (they are untrusted data).
# SPDX-License-Identifier: GPL-2.0-only
set -eu
A=${AMIGA_ROOT:-/opt/amiga}
COPPERLINE_DIR=${COPPERLINE_DIR:-/opt/copperline}
WORK=${WORK:-$(mktemp -d "${TMPDIR:-/tmp}/bureau-setup.XXXXXX")}
HERE=$(cd "$(dirname "$0")" && pwd)
gcc_too=0 copperline=0 os314=0
while [ $# -gt 0 ]; do
	case $1 in
	--gcc) gcc_too=1; shift ;;
	--copperline) copperline=1; shift ;;
	--os314) os314=1; shift; break ;;
	*) sed -n '2,/^# SPDX/p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
	esac
done

say() { echo "setup-dev: $*"; }
get() { # URL FILE
	curl -sfL --retry 3 --max-time 600 -o "$2" "$1" || { say "cannot download $1"; exit 1; }
}
lha_x() { # ARCHIVE DIR WANTED: unpack into a new directory of its own; lhasa can exit 1 after
	# unpacking everything (mui38dev.lha does), so what counts is that WANTED came out
	mkdir -p "$2" && (cd "$2" && lhasa xq "$1" >/dev/null 2>&1) || true
	[ -e "$2/$3" ] || { say "unpacking $1 gave no $3"; exit 1; }
}

say "apt packages"
export DEBIAN_FRONTEND=noninteractive
apt-get update -q >/dev/null
apt-get install -y -q build-essential gcc-multilib curl ca-certificates python3 python3-pip \
	libssl-dev openssl qpdf poppler-utils valgrind librsvg2-bin imagemagick \
	lhasa jlha-utils fs-uae xvfb xdotool >/dev/null
say "Python packages"
PIPS="amitools pillow numpy tifffile psd-tools fonttools reportlab pycryptodome pypdf python-docx python-pptx icalendar vobject python-dateutil"
pip install -q $PIPS 2>/dev/null || pip install -q --break-system-packages $PIPS

mkdir -p "$WORK" "$A"
cd "$WORK"

if [ ! -x "$A/vbcc/bin/vc" ] || [ ! -d "$A/vbcc/targets/m68k-amigaos/lib" ]; then
	say "vbcc, vasm, vlink and the m68k-amigaos target"
	get http://www.ibaug.de/vbcc/vbcc_linux_x64.tar.gz vbcc.tar.gz
	mkdir x-vbcc && tar xzf vbcc.tar.gz -C x-vbcc
	[ -x x-vbcc/vbcc/bin/vc ] && [ -f x-vbcc/vbcc/targets/m68k-amigaos/lib/vc.lib ] ||
		{ say "the vbcc bundle is not laid out as expected"; exit 1; }
	rm -rf "$A/vbcc.old"; [ -d "$A/vbcc" ] && mv "$A/vbcc" "$A/vbcc.old"
	mv x-vbcc/vbcc "$A/vbcc"
fi
if [ ! -d "$A/ndk/Include_H" ]; then
	say "NDK 3.2"
	get http://aminet.net/dev/misc/NDK3.2.lha ndk.lha
	lha_x "$WORK/ndk.lha" x-ndk Include_H
	mkdir -p "$A/ndk"
	cp -R x-ndk/Include_H x-ndk/SANA+RoadshowTCP-IP x-ndk/Autodocs "$A/ndk/"
fi
if [ ! -f "$A/mui/include/libraries/mui.h" ]; then
	say "MUI 3.8 developer headers"
	get http://aminet.net/dev/mui/mui38dev.lha mui.lha
	lha_x "$WORK/mui.lha" x-mui MUI/Developer/C/Include/libraries/mui.h
	mkdir -p "$A/mui"
	cp -R x-mui/MUI/Developer/C/Include "$A/mui/include"
fi
if [ ! -d "$A/amissl/Developer/include/openssl" ]; then
	say "AmiSSL 5 SDK"
	get http://aminet.net/util/libs/AmiSSL-v5-SDK.lha amissl.lha
	lha_x "$WORK/amissl.lha" x-amissl AmiSSL/Developer/include/openssl
	mkdir -p "$A/amissl"
	cp -R x-amissl/AmiSSL/Developer "$A/amissl/"
fi
if [ $gcc_too = 1 ] && [ ! -x "$A/gcc/bin/m68k-amigaos-gcc" ]; then
	say "amiga-gcc (optional: 190 MB from franke.ms, which can be very slow)"
	if curl -sfL --retry 2 --max-time 1800 -o gcc.tgz https://franke.ms/download/amiga-gcc.tgz &&
	   mkdir x-gcc && tar xzf gcc.tgz -C x-gcc; then
		g=$(dirname "$(dirname "$(find x-gcc -path '*/bin/m68k-amigaos-gcc' | head -1)")")
		if [ -n "$g" ] && [ "$g" != . ]; then rm -rf "$A/gcc"; mv "$g" "$A/gcc"
		else say "no m68k-amigaos-gcc in the archive: skipped"; fi
	else
		say "amiga-gcc could not be downloaded: skipped (the vbcc builds don't need it)"
	fi
	[ -x "$A/gcc/bin/m68k-amigaos-gcc" ] || gcc_too=0
fi

say "checking vbcc with the NDK and MUI headers"
printf '#include <proto/dos.h>\n#include <libraries/mui.h>\nint main(void){PutStr("ok\\n");return 0;}\n' >hi.c
PATH=$A/vbcc/bin:$PATH VBCC=$A/vbcc "$A/vbcc/bin/vc" +aos68k -c99 -O2 -cpu=68020 \
	-I"$A/ndk/Include_H" -I"$A/mui/include" -o hi hi.c -lamiga
[ "$(od -A n -N 4 -t x1 hi | tr -d ' ')" = "000003f3" ] || { say "vbcc made no Amiga executable"; exit 1; }
if [ $gcc_too = 1 ]; then
	printf 'int main(){return 0;}\n' >hi.cpp
	"$A/gcc/bin/m68k-amigaos-g++" -O2 -o hipp hi.cpp && [ "$(od -A n -N 4 -t x1 hipp | tr -d ' ')" = "000003f3" ] ||
		{ say "amiga-gcc made no Amiga executable"; exit 1; }
fi

if [ $copperline = 1 ]; then
	say "Copperline (about 15 minutes)"
	apt-get install -y -q libasound2-dev libudev-dev pkg-config mesa-vulkan-drivers git >/dev/null
	command -v cargo >/dev/null || { say "no cargo: install Rust (rustup, 1.95 or newer) first"; exit 1; }
	[ -d "$COPPERLINE_DIR/.git" ] || git clone -q --depth 1 https://github.com/CopperlineHQ/copperline "$COPPERLINE_DIR"
	# only the emulator, two jobs and thin LTO: the default fat-LTO build of all its programs
	# needs more than 16 GB (Riptide's notes). Copperline is GPL-3: a tool only, never copied in.
	(cd "$COPPERLINE_DIR" && CARGO_PROFILE_RELEASE_LTO=thin CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16 \
		cargo build -q --release --locked --bin copperline -j 2)
	ln -sf "$COPPERLINE_DIR/target/release/copperline" /usr/local/bin/copperline
fi

{
	echo "VBCC=$A/vbcc"
	echo "NDK=$A/ndk/Include_H"
	echo "NETINC=$A/ndk/SANA+RoadshowTCP-IP/netinclude"
	echo "MUI=$A/mui/include"
	echo "AMISSL_SDK=$A/amissl/Developer"
	[ -x "$A/gcc/bin/m68k-amigaos-gcc" ] && echo "AMIGA_GCC=$A/gcc"
	echo "made $(date -u +%Y-%m-%dT%H:%MZ) by setup-dev.sh"
} >"$A/READY"

if [ $os314 = 1 ]; then
	sh "$HERE/setup-os314.sh" "$@"
fi
say "done: $(tr '\n' ' ' <"$A/READY")"
