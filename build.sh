#!/usr/bin/env bash
# shellcheck disable=SC2164

WORKDIR="${WORKDIR:-$(pwd)}"
TODO="${TODO:-kernel}"

KERNEL_NAME="larpezius"
USER="linastorvaldz"
HOST="gacorprjkt"
TIMEZONE="Asia/Makassar"
ANYKERNEL_REPO="https://github.com/linastorvaldz/AnyKernel3"
ANYKERNEL_BRANCH="larpezius"
KERNEL_DEFCONFIG="gki_defconfig"
KERNEL_REPO="https://github.com/linastorvaldz/kernel_a15-6.6_larpezius"
KERNEL_BRANCH="master"

CONFIG_TO_MERGE="larpezius.fragment"
CLANG_URL="https://github.com/linastorvaldz/stuffs/releases/download/clang-r510928/clang-r510928.tar.gz"
CLANG_BRANCH="" # if it's a github repo
AK3_ZIP_NAME="$KERNEL_NAME-KVER-BUILD_DATE.zip"
OUTDIR="$WORKDIR/out"
KSRC="$WORKDIR/ksrc"
PATCHES="$WORKDIR/patches"
USE_CCACHE="${USE_CCACHE:-0}"
CCACHE_DIR="${CCACHE_DIR:-$WORKDIR/.ccache}"

# Handle error
exec > >(tee "$WORKDIR/build.log") 2>&1
trap 'error "Failed at line $LINENO [$BASH_COMMAND]"' ERR

# Import functions
source "$WORKDIR/functions.sh"

BUILDER_COMMIT=$(git -C "$WORKDIR" log -1 --format='%h %s' 2>/dev/null || echo "unknown")

# Set timezone for this process without changing the host system.
export TZ="${TZ:-$TIMEZONE}"

# Clone kernel source
log "Cloning kernel source from $(simplify_gh_url "$KERNEL_REPO")"
git clone -q --depth=1 --recurse-submodules "$KERNEL_REPO" -b "$KERNEL_BRANCH" "$KSRC"

cd "$KSRC"
KERNEL_VERSION=$(make kernelversion)
DEFCONFIG_FILE=$(find ./arch/arm64/configs -name "$KERNEL_DEFCONFIG")
cd "$WORKDIR"

# Download Clang
CLANG_DIR="$WORKDIR/clang"
CLANG_BIN="${CLANG_DIR}/bin"
if [[ -z "$CLANG_BRANCH" ]]; then
  log "🔽 Downloading Clang..."
  wget -qO clang-archive "$CLANG_URL"
  mkdir -p "$CLANG_DIR"
  case "$(basename $CLANG_URL)" in
    *.tar.* | *.tgz)
      tar -xf clang-archive -C "$CLANG_DIR"
      ;;
    *.7z)
      7z x clang-archive -o"${CLANG_DIR}/" -bd -y > /dev/null
      ;;
    *)
      error "Unsupported file format"
      ;;
  esac
  rm clang-archive

  if [[ $(find "$CLANG_DIR" -mindepth 1 -maxdepth 1 -type d | wc -l) -eq 1 ]] \
    && [[ $(find "$CLANG_DIR" -mindepth 1 -maxdepth 1 -type f | wc -l) -eq 0 ]]; then
    SINGLE_DIR=$(find "$CLANG_DIR" -mindepth 1 -maxdepth 1 -type d)
    mv "$SINGLE_DIR"/* "$CLANG_DIR"/
    rm -rf "$SINGLE_DIR"
  fi
else
  log "🔽 Cloning Clang..."
  git clone --depth=1 -q "$CLANG_URL" -b "$CLANG_BRANCH" "$CLANG_DIR"
fi

export PATH="${CLANG_BIN}:$PATH"

# Extract clang version
COMPILER_STRING=$(clang --version | head -n 1 | sed 's/(https..*//' | sed 's/ version//')

cd "$KSRC"

# Declare needed variables
export KBUILD_BUILD_USER="$USER"
export KBUILD_BUILD_HOST="$HOST"
export KBUILD_BUILD_TIMESTAMP="$(date)"
BUILD_DATE="$(date +%s)"
MAKE_ARGS=(
  LLVM=1
  LLVM_IAS=1
  ARCH=arm64
  CROSS_COMPILE=aarch64-linux-gnu-
  CROSS_COMPILE_COMPAT=arm-linux-gnueabi-
  KCFLAGS='-w'
  "O=$OUTDIR"
  "-j$(nproc --all)"
)
if [[ "$USE_CCACHE" == "1" ]]; then
  command -v ccache >/dev/null 2>&1 || error "USE_CCACHE=1 but ccache is not installed"
  mkdir -p "$CCACHE_DIR"
  export CCACHE_DIR
  MAKE_ARGS+=("CC=ccache clang")
  log "Using ccache (cache directory: $CCACHE_DIR)"
elif [[ "$USE_CCACHE" != "0" ]]; then
  error "USE_CCACHE must be 0 or 1"
fi
KERNEL_IMAGE="$OUTDIR/arch/arm64/boot/Image"
MODULE_SYMVERS="$OUTDIR/Module.symvers"

text=$(
  cat << EOF
*${KERNEL_NAME} Kernel Build*
📦 *Kernel version:* \`${KERNEL_VERSION}\`
🕒 *Build time:* \`${KBUILD_BUILD_TIMESTAMP}\`
🛠 *Compiler:* \`${COMPILER_STRING}\`
EOF
)

log "Generating .config..."
make "${MAKE_ARGS[@]}" "$KERNEL_DEFCONFIG"

# Merge config fragments into the generated configuration.
if [[ -n "$CONFIG_TO_MERGE" ]]; then
  log "Merging configs..."
  CONFIG_FRAGMENTS=()
  DEFCONFIG_DIR="$(dirname "$DEFCONFIG_FILE")"
  for config in $CONFIG_TO_MERGE; do
    if [[ -f "$DEFCONFIG_DIR/$config" ]]; then
      CONFIG_FRAGMENTS+=("$DEFCONFIG_DIR/$config")
    elif [[ -f "$WORKDIR/configs/$config" ]]; then
      CONFIG_FRAGMENTS+=("$WORKDIR/configs/$config")
    else
      error "Config fragment not found: $config"
    fi
  done

  "$KSRC/scripts/kconfig/merge_config.sh" -m -O "$OUTDIR" \
    "$OUTDIR/.config" "${CONFIG_FRAGMENTS[@]}"
  make "${MAKE_ARGS[@]}" olddefconfig
fi

# Upload defconfig if we are doing defconfig
if [[ $TODO == "defconfig" ]]; then
  if telegram_enabled; then
    log "Uploading defconfig..."
    send_msg "$(curl -s sendit.sh -T "$OUTDIR/.config")"
  else
    log "Telegram credentials unavailable; defconfig is at $OUTDIR/.config"
  fi
  exit 0
fi

# Build the actual kernel
log "Building kernel..."
make "${MAKE_ARGS[@]}" Image modules

# rtl8188eus
log "Building rtl8188eus driver..."
git clone --depth=1 -q https://github.com/SimplyCEO/rtl8188eus "$KSRC/rtl8188eus"
cd "$KSRC/rtl8188eus"
patch -p1 < "$WORKDIR/patches/rtl8188eus.patch"
make KSRC="$KSRC" "${MAKE_ARGS[@]}" KBUILD_MODPOST_WARN=1 modules

if [[ "$USE_CCACHE" == "1" ]]; then
  log "ccache statistics:"
  ccache --show-stats
fi

# Check KMI Function symbol
$WORKDIR/kmi-check.py "$KSRC/android/abi_gki_aarch64.stg" "$MODULE_SYMVERS" || true

cd "$WORKDIR"

# Clone AnyKernel
log "Cloning anykernel from $(simplify_gh_url "$ANYKERNEL_REPO")"
git clone -q --depth=1 $ANYKERNEL_REPO -b $ANYKERNEL_BRANCH anykernel

KERNEL_COMMIT=$(git -C "$KSRC" log -1 --format='%h %s' 2>/dev/null || echo "unknown")
ANYKERNEL_COMMIT=$(git -C "$WORKDIR/anykernel" log -1 --format='%h %s' 2>/dev/null || echo "unknown")
text+=$'\n\n*Build commits*\n'
text+=$'• Builder:\n```\n'"${BUILDER_COMMIT}"$'\n```\n'
text+=$'• Kernel source:\n```\n'"${KERNEL_COMMIT}"$'\n```\n'
text+=$'• AnyKernel:\n```\n'"${ANYKERNEL_COMMIT}"$'\n```'

cd anykernel

# Strip and copy system_dlkm modules
NOT_FOUND=""
mkdir -p _system_dlkm_modules
while IFS= read -r line || [[ -n "$line" ]]; do
  [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
  read -r -a modules <<< "$line"
  for i in "${modules[@]}"; do
    MOD_PATH="$(find "$OUTDIR" -type f -name "$i" -print -quit)"
    if [[ -n "$MOD_PATH" ]]; then
      strip_kmod "$MOD_PATH" "$PWD/_system_dlkm_modules"
    else
      NOT_FOUND+="$i "
    fi
  done
done < "$WORKDIR/system_dlkm_modules_list.txt"
if [ -n "$NOT_FOUND" ]; then
  error "Not Found: $NOT_FOUND"
fi

# Remove unnecessary files
rm -f LICENSE README.md

# Zip the anykernel
log "Zipping anykernel..."
cp "$KERNEL_IMAGE" .
AK3_ZIP_NAME=${AK3_ZIP_NAME//KVER/$KERNEL_VERSION}
AK3_ZIP_NAME=${AK3_ZIP_NAME//BUILD_DATE/$BUILD_DATE}
zip -r9 "$WORKDIR/$AK3_ZIP_NAME" ./*

cd "$WORKDIR"

# rtl8188eus
cd "$WORKDIR/module-template/rtl8188eu"
rtl8188eus_zn="rtl8188eus-$BUILD_DATE.zip"
strip_kmod "$KSRC/rtl8188eus/8188eu.ko" "$PWD"
zip -r9 "$WORKDIR/$rtl8188eus_zn" ./*

cd "$WORKDIR"

if telegram_enabled; then
  upload_file "$WORKDIR/$AK3_ZIP_NAME" "$text"
  upload_file "$WORKDIR/$rtl8188eus_zn" "RTL8188EUS Driver (Module)"
  upload_file "$WORKDIR/build.log"
else
  log "Telegram credentials unavailable; artifacts are in $WORKDIR"
fi

exit 0
