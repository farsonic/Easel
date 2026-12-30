# Bureau — development environment

How to set up a Linux machine (or a Claude Code cloud session) to build, test and package the
Bureau programs (Quill, Ledger, Easel, Folio, Dispatch) and Cornerstone, and to run them on
emulated Amigas with AmigaOS 3.1.4 and RTG. This file, `tools/setup-dev.sh` and
`tools/setup-os314.sh` are the same in all six repositories; change them in all or none. It
follows Riptide's `docs/DEVELOPMENT.md` (github.com/farsonic/riptide), whose
`tests/amiga/setup-os314.sh` the OS 3.1.4 script comes from.

Everything here was set up on Ubuntu 24.04 (x86-64), as root.

## 1. Toolchains: `tools/setup-dev.sh`

```
tools/setup-dev.sh                    # packages, vbcc/vasm/vlink, NDK 3.2, MUI 3.8, AmiSSL 5 SDK
tools/setup-dev.sh --gcc              # also amiga-gcc (C++)
tools/setup-dev.sh --copperline       # also the Copperline emulator (about 15 minutes more)
tools/setup-dev.sh --os314 ROM ADFDIR [PrismRTG.lha]   # also AmigaOS 3.1.4 (section 4)
```

It installs:

| What | Where | Used for |
|---|---|---|
| vbcc 0.9h, vasm, vlink with the m68k-amigaos target and Unix-host configs (ibaug.de's Linux bundle) | `/opt/amiga/vbcc` | every Amiga build (`VBCC`) |
| NDK 3.2 (Aminet `dev/misc/NDK3.2.lha`): `Include_H`, Roadshow's `netinclude`, Autodocs | `/opt/amiga/ndk` | headers (`NDK`, `NETINC`) |
| MUI 3.8 developer headers (Aminet `dev/mui/mui38dev.lha`) | `/opt/amiga/mui/include` | the MUI programs (`MUI`); never committed: it may only be redistributed whole |
| AmiSSL 5 SDK (Aminet `util/libs/AmiSSL-v5-SDK.lha`) | `/opt/amiga/amissl/Developer` | Dispatch's TLS (`AMISSL_SDK`) |
| amiga-gcc (franke.ms prebuilt, `--gcc`) | `/opt/amiga/gcc` | C++ (Emu68Bench and the like) |
| gcc, 32-bit gcc, OpenSSL, qpdf, poppler-utils, valgrind, librsvg, ImageMagick | `/usr/bin` | native tests (Folio's qpdf/pdfsig/valgrind checks, Dispatch's TLS tests, `-m32` runs, Easel's SVG check) |
| lhasa (unpacks `.lha`), jlha-utils (writes `.lha`: Ubuntu's `lha` is lhasa and only extracts) | `/usr/bin` | packaging |
| amitools (`vamos`, `xdftool`), Pillow, numpy, tifffile, psd-tools, fontTools, reportlab, pycryptodome, pypdf, python-docx, python-pptx, icalendar, vobject, dateutil | pip | the Python checks, ADF images |
| fs-uae, xvfb, xdotool | `/usr/bin` | FS-UAE runs (AROS ROM or Kickstart 3.1.4) |
| Copperline (`--copperline`) | `/opt/copperline`, `/usr/local/bin/copperline` | headless Amiga with RTG and scripted input |

The defaults are what every `build.sh` expects, so nothing needs setting. The script writes
`/opt/amiga/READY` (the variables, for scripts that want them) once vbcc has built an Amiga
executable with the NDK and MUI headers. Running it again keeps what is there.

Notes:

* vbcc from the bundle rather than built from source as Riptide does: it is the build every
  program here was checked with (2026-11-20), configs included (`+aos68k`, and each program's
  `tools/vbcc-aos68k-fpu`, which point at `$VBCC/targets/m68k-amigaos`).
* Copperline's default release profile (fat LTO, all its programs) needs more than 16 GB;
  `--bin copperline` with thin LTO and `-j 2` builds in about 14 minutes. Needs Rust 1.95 or
  newer, `libasound2-dev`, `libudev-dev`, `pkg-config`. Copperline is GPL-3: a tool only, never
  copied into these programs (GPL-2.0-only).

Network hosts it needs: archive.ubuntu.com, pypi.org, www.ibaug.de, aminet.net; franke.ms
(`--gcc`); github.com and crates.io (`--copperline`). In a Claude Code cloud session they must
be allowed by the environment's network settings; the script can be the environment's setup
script, so every new session starts with the toolchains.

## 2. Building and testing

| Program | Native tests (what CI runs) | Amiga binary |
|---|---|---|
| Quill | the `cc ... core/*.c tests/coretest.c tests/test_wp*.c` line in CLAUDE.md | `./build.sh` (tests, then vbcc; about 10 minutes) |
| Ledger | `sh tools/test.sh` | `./build.sh` |
| Easel | `sh tools/test.sh` (40 minutes or more; dav1d with sanitizers the first time) | `./build.sh fast` (`./build.sh` tests first) |
| Folio | `sh tools/test.sh` (`FUZZ=1` fuzzes a minute too) | `./build.sh fast` |
| Dispatch | `sh tools/test.sh` | `./build.sh fast` (with AmiSSL from `/opt/amiga/amissl`) |
| Cornerstone | `sh tools/test.sh` | `sh example/build.sh fast` (Jotter) |

`TMP=<dir>` puts test builds somewhere other than `/tmp`. On a shared machine run heavy suites one
or two at a time.

## 3. Packaging

Each program's README ("Building") and its `tools/package.sh` or CLAUDE.md say how; the suite
package is Quill's `suite/package.sh` (Bureau). Packages are `.lha`, made with jlha, never
committed: attach them to GitHub releases. Every package script refuses certificate or key
material. Cloud sessions cannot push tags or create releases; the maintainer does that step.

## 4. Emulators

| Emulator | ROM | Used for |
|---|---|---|
| vamos (amitools) | none (emulated libraries) | quick runs of command-line programs (its FPU emulation is unreliable) |
| FS-UAE | the built-in AROS ROM (with Zune), or Kickstart 3.1.4 (`KICKSTART=`) | interface checks under xvfb |
| Copperline | Kickstart 3.1.4 | runs with RTG and scripted input |

### AmigaOS 3.1.4 and PrismRTG: `tools/setup-os314.sh`

You need your own copies of the A1200 Kickstart 3.1.4 (46.143), the six Workbench 3.1.4 disks
and, for RTG, `PrismRTG.lha` (0.3.7 or later). The ROM and the disks are copyrighted: they live
outside the trees (default `/root/amiga-os314`, `OS314=` to change, shared with Riptide's
tests) and never go into git or a package.

```
tools/setup-os314.sh kick.a1200.46.143 ADFDIR [PrismRTG.lha]
```

It unpacks each disk with `xdftool` and installs what Install3.1.4 would on a hard disk, then:

| Folder | Contents |
|---|---|
| `system/` | Workbench 3.1.4 |
| `system-rtg/` | the same plus PrismRTG, booting to Workbench on a Picasso II at 640x480 in 24-bit |
| `copperline/wb314.toml`, `wb314-rtg.toml` | Copperline configurations (A1200, the folder as `System:`) |

PrismRTG 0.3.7 brings its own Picasso II driver (`picasso2.buffer`); Picasso96 is not needed.
The Picasso II's real modes: 640x480 in 8, 16 and 24 bits, 800x600 in 8 and 16, 1024x768 in 8.
With 8 MB Fast RAM the Zorro II area has no room for its video memory, so the RTG configuration
uses 4 MB. Riptide's DEVELOPMENT.md has the details found while setting this up.

**MUI.** Workbench 3.1.4 has no MUI. The MUI programs need MUI 3.8 (or MUI 5) installed into the
system folder from your own copy of its user archive (not installed by the script: MUI's user
archive is not ours to fetch); Zune comes only with the AROS ROM.

### Running the programs on it

* **Memory.** The RTG system has 4 MB Fast RAM (Zorro II room), less than Quill alone. For the
  programs, add CPU-slot RAM, which takes no Zorro II space, and a 68040 (the programs' CPU):
  `[memory]` `accelerator = "64M"` and `[cpu]` `model = "68040"`, `jit = true` in a copy of
  `wb314-rtg.toml`.
* **The drawer.** Mount a host folder as a second volume (`[[filesys]]`, `volume = "Work"`) holding
  the program with its Fonts, TrueType and Dict drawers (from Quill's `fonts-amiga/`, `fonts/` and
  `dict/`), as a single-app package has them.
* **Start it after the Workbench.** Started from `S:User-Startup` itself, a program that opens its
  window quickly (Ledger, Folio) meets the Workbench's own reset at the end of the boot: "Intuition is
  attempting to reset the Workbench screen", and the Workbench falls back to a 640x256 native mode.
  Start it in the background with a pause instead: in `S:User-Startup`
  `Run >NIL: Execute Work:autorun`, and `Wait 20` before the program in that script. Language:
  `language=de` in `PROGDIR:<Program>.prefs` (Quill, Ledger, Dispatch) or `LANG=de` (Easel, Folio).
* **MUI 3.8** from Aminet's `util/libs/mui38usr.lha`: its `MUI` drawer copied to `SYS:MUI` and the
  block its installer adds to `S:User-Startup` (`Assign MUI:`, `MUI:Libs` to `LIBS:`, `MUI:Locale`
  to `LOCALE:`).

Checked this way (2026-12-30): all five programs start and draw in English and German at 640x480 in
24-bit; the runs found garbled ribbon captions in Quill and Ledger (a vbcc -O2 miscompile, fixed) and
a dav1d file that the bundle's vbcc wouldn't compile (Easel, fixed).

### Copperline

Run it from its configuration's directory:

```
cd /root/amiga-os314/copperline
copperline --config wb314-rtg.toml --noaudio --native-screenshots \
    --screenshot-after 40 wb.png
```

Headless runs take timed actions in emulated seconds: `--screenshot-after S FILE`,
`--mouse-to-after S X Y` (coordinates of the 716x540 capture), `--click-after S left MS`,
`--type-after S TEXT`, `--press-after S KEY`. Workbench 3.1.4 is up after about 8 s of real time.
`[[filesys]]` mounts a host folder (bootable with `bootpri`): put a program's drawer next to the
system folder and mount it as a second volume.

## 5. Rules

* Never commit or package Kickstart ROMs, Workbench disks, MUI, Picasso96, the MUI SDK, the
  AmiSSL SDK or other third-party binaries.
* Downloaded archives are untrusted: unpack each into its own directory.
* Commits stay focused, with messages that say why.
