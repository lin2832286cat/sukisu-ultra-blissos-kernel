#!/bin/sh
# build-kernel.sh —— SukiSU Ultra 内核一键编译（同源一次完成）
#
# 铁律：bzImage 与 modules 必须同一条命令、同一编译器、同一源码树一次完成，
#       否则 module_layout CRC 失配 → i915 拒载 → 卡 logo（实为图形未接管）。

set -e

CC_WRAP="${CC_WRAP:-/root/cc-std11}"

echo "==> 编译内核 + 模块（同源一次完成）"
make CC="$CC_WRAP" HOSTCC="$CC_WRAP" bzImage modules

echo "==> 校验版本（uname 必须零偏差）"
grep -E '^CONFIG_LOCALVERSION|^CONFIG_LOCALVERSION_AUTO' .config || true

echo "==> 完成。产物：arch/x86/boot/bzImage + 全部 *.ko"
