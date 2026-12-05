#!/usr/bin/env bash
# Rebuilds the kernel from scratch. Run from an empty working directory.
set -euo pipefail

KERNEL_BRANCH="14.0-raphael"
KERNEL_REPO="https://github.com/crdroidandroid/android_kernel_xiaomi_sm8150"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

git clone --depth=1 -b "$KERNEL_BRANCH" "$KERNEL_REPO" kernel
cd kernel

# Loukious QCACLD-3.0 frame-injection patch (see patches/README.md).
# Applies ~47/49 files cleanly; the two rejected hunks (Kbuild, default_defconfig)
# are cosmetic (compiler warning flags / build timestamp) and are skipped.
git apply --reject --whitespace=fix "$HERE/patches/0001-loukious-frame-injection.patch" || true
rm -f drivers/staging/qcacld-3.0/Kbuild.rej \
      drivers/staging/qcacld-3.0/configs/default_defconfig.rej

export ARCH=arm64
mkdir -p out
make O=out ARCH=arm64 raphael_defconfig
scripts/kconfig/merge_config.sh -O out -m out/.config "$HERE/configs/rt2800usb-bt.config"

M="O=out ARCH=arm64 CC=clang LD=ld.lld AR=llvm-ar NM=llvm-nm OBJCOPY=llvm-objcopy \
   CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi- \
   CLANG_TRIPLE=aarch64-linux-gnu- LLVM_IAS=1"

make $M olddefconfig
make $M -j"$(nproc)" Image.gz

echo "Kernel image: kernel/out/arch/arm64/boot/Image.gz"
echo "Pack it into an AnyKernel3 zip (https://github.com/osm0sis/AnyKernel3) for raphael/raphaelin."
