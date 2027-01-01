#!/bin/sh
# integrate-sukisu.sh —— 集成 SukiSU Ultra 到内核源码树
#
# 非 GKI 内核（如 BlissOS 16.9.7 的 6.1.112-gloria-xanmod1）使用 nongki 分支。

set -e

BRANCH="${1:-nongki}"

echo "==> 集成 SukiSU Ultra（分支：$BRANCH）"
curl -LSs "https://raw.githubusercontent.com/SukiSU-Ultra/SukiSU-Ultra/main/kernel/setup.sh" | bash -s "$BRANCH"

echo "==> 检查手动 hook 配置"
echo "请确保 defconfig 包含："
echo "  CONFIG_KSU=y"
echo "  CONFIG_KSU_MANUAL_HOOK=y   # 非 GKI 默认 hook 方法"
echo "  CONFIG_KPROBES=y"
echo "  CONFIG_KALLSYMS=y"
echo "  CONFIG_KALLSYMS_ALL=y      # 非 GKI 使用 KPM 需要"
