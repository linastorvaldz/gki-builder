# Repository guidance

## Project overview

This repository contains Bash scripts for building an arm64 Android GKI kernel,
building the external `rtl8188eus` module, collecting system DLKM modules, and
packaging the results with AnyKernel3.

## Important files

- `build.sh` orchestrates the build and packaging flow.
- `functions.sh` provides logging, Telegram upload, and kernel module stripping
  helpers.
- `system_dlkm_modules_list.txt` lists module basenames to collect. Entries may
  be whitespace-separated on one or more lines; process each module name as an
  individual token.
- `patches/rtl8188eus.patch` applies the local change to the external driver.
- `kmi-check.py` checks module symbols against the kernel ABI data.
- `.github/workflows` github workflows configuration, the owner always uses it to run the script.

## Build paths and modules

- `WORKDIR` is the current working directory when `build.sh` starts.
- `KSRC` defaults to `$WORKDIR/ksrc` and holds the kernel source and external
  driver source.
- `OUTDIR` defaults to `$WORKDIR/out`. The kernel make arguments include
  `O=$OUTDIR`; in-tree kernel outputs, including `.ko` files, should be located
  under this directory.
- The external `rtl8188eus` module is built from `$KSRC/rtl8188eus` and the
  script expects its result at `$KSRC/rtl8188eus/8188eu.ko`.
- Keep module lookup based on `OUTDIR` for in-tree modules. Do not assume the
  build log's relative `LD [M]` paths are paths relative to `WORKDIR`.

## Change and verification guidance

- Keep changes focused on the build scripts, module list, or packaging flow.
- Preserve Bash array quoting when passing `MAKE_ARGS`; it contains individual
  make variables and options, including the output directory.
- The build is not a routine validation command: it clones repositories,
  downloads a compiler, builds a kernel, and can send messages and artifacts to
  Telegram using `TG_BOT_TOKEN` and `TG_CHAT_ID`. Do not run it unless the user
  asks for a build.
- For script-only edits, inspect the diff and use a targeted syntax or static
  check when verification is requested. Do not upload files or send Telegram
  messages as part of local verification.
- Treat the kernel source, compiler archive, and AnyKernel3 branch as external
  inputs. Do not make assumptions about their contents without checking the
  relevant build log or source.