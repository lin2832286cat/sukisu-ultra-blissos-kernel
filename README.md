# SukiSU Ultra 内核 — BlissOS 16.9.7（非 GKI）重构

基于 [SukiSU Ultra](https://github.com/SukiSU-Ultra/SukiSU-Ultra)（KernelSU 社区增强分支），
为 **BlissOS 16.9.7（Android 13，非 GKI 内核 `6.1.112-gloria-xanmod1`）** 重构的内核 root 方案。

> 本仓库记录「如何实现（构建过程）」与「如何完善（踩坑与结论）」的完整链路。

---

## 为什么用 SukiSU Ultra

| 对比 | 原版 KernelSU | SukiSU Ultra |
|---|---|---|
| 非 GKI 支持 | 官方自 v1.0 起**放弃非 GKI** | **恢复非 GKI 支持** |
| 模块系统 | OverlayFS | Magic Mount |
| 隐藏能力 | 需 ZygiskNext | **内置 Zygisk（NyaZygisk）** |
| 内核补丁 | 无 | **内置 KPM**（Kernel Patch Modules） |

BlissOS 16.9.7 是**非 GKI 内核**，原版 KernelSU 对非 GKI 支持有限，故替换为 SukiSU Ultra。

---

## 快速开始

```sh
# 1. 集成 SukiSU Ultra（非 GKI）
bash scripts/integrate-sukisu.sh nongki

# 2. 追加 defconfig 片段
cat configs/blissos-sukisu.conf >> 你的defconfig

# 3. 编译（一条命令同源一次完成）
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

---

## 目录结构

```
sukisu-ultra-kernel/
├── README.md                    # 本文件
├── LICENSE                      # GPL-3.0（脚本）/ GPL-2.0（内核）
├── scripts/
│   ├── cc-std11                 # gnu11 编译包装器（绕开 gcc-15 gnu23）
│   ├── build-kernel.sh          # 一键编译（同源一次完成）
│   └── integrate-sukisu.sh      # SukiSU 集成脚本
├── configs/
│   └── blissos-sukisu.conf      # defconfig 配置片段
└── docs/
    ├── build.md                 # 完整构建过程
    ├── integrate.md             # SukiSU 集成详解
    └── troubleshooting.md       # 踩坑排查（5 个坑）
```

---

## 核心结论（铁律）

1. **`bzImage modules` 一条命令同源一次完成**（否则模块 CRC 失配 → i915 拒载 → 卡 logo）；
2. **不要把 `=m` 全转 `=y`**（保持 3375 `=m` / 2624 `=y`）；
3. **`uname` 锁定零偏差**（`6.1.112-gloria-xanmod1`）；
4. **SukiSU 主号显式钉 41049**（Kbuild 算式 fallback 会变 13000）；
5. **UAPI 错配 = root 红条 + 蓝牙同时挂**（先查 UAPI 再看蓝牙）。

---

## 文档

- [构建过程](docs/build.md) — 从零到可刷入内核的完整流程
- [集成详解](docs/integrate.md) — 分支 / hook / KPM / 版本号机制
- [踩坑排查](docs/troubleshooting.md) — 5 个坑的现象/根因/定位/解决
- [问题与解决方案全记录](docs/problems-and-solutions.md) — 三层版本号 + 编译 9 坑 + 管理器 6 坑 + 死路 + 铁律 + 排障表

## 许可证

见 [LICENSE](LICENSE)：脚本与文档 GPL-3.0-or-later，内核 GPL-2.0-only。

## 上游

- [SukiSU Ultra](https://github.com/SukiSU-Ultra/SukiSU-Ultra)
- [KernelSU](https://github.com/tiann/KernelSU)
