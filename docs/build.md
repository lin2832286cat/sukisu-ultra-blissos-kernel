# 构建过程（完整版 · 面向第三方）

> 本文面向**想要自己构建或使用这个内核的第三方用户**，不只是项目作者自己。
> 每一步都讲「怎么做」+「为什么这么做（遇到过什么问题）」+「结论」，保证前后一致。

---

## 0. 这是什么（写给第三方）

这是一个给 **BlissOS 16.9.7**（Android 13，x86_64）用的定制内核：

- 内核版本：`6.1.112-gloria-xanmod1`（**非 GKI** 内核）；
- 集成了 **SukiSU Ultra**（KernelSU 社区增强分支），提供内核级 root；
- 产物：`kernel.img`（内核）+ 配套驱动模块集（见 [sukisu-ultra-blissos-driver-modules](https://github.com/lin2832286cat/sukisu-ultra-blissos-driver-modules)）。

**你需要了解的基础概念**：

| 概念 | 一句话解释 |
|---|---|
| GKI | Google 通用内核镜像；BlissOS 16.9.7 用的是**非 GKI**（厂商定制内核） |
| root 方案 | 给 Android 提权的机制；本项目用 SukiSU Ultra（内核级 root） |
| hook | 拦截内核/系统调用的方式；非 GKI 只能用「手动 hook」 |
| 模块 CRC | 内核模块与内核之间的版本校验；不一致会导致驱动拒载 |

---

## 1. 前置要求

| 项 | 要求 |
|---|---|
| 内核源码树 | BlissOS 16.9.7 的 `6.1.112-gloria-xanmod1` 源码（本项目的 `kernel-gloria`） |
| 编译器 | gcc（本项目 gcc-15）+ `cc-std11` 包装器 |
| 系统 | Linux/WSL（本项目在 WSL Ubuntu 里构建） |
| 集成脚本 | SukiSU Ultra 的 `kernel/setup.sh` |

---

## 2. 环境准备（为什么 gcc + cc-std11）

### 2.1 为什么换编译器（clang-17 → gcc）

官方内核是 `jack@orion` 用 **clang-17.0.4** 编译的。我们重编改用 **gcc**（WSL 默认工具链）。

这一步本身没问题，但它埋下「模块 CRC 失配」的种子（见 §5.1）——**编译器不同，CRC 就不同**。

### 2.2 为什么需要 cc-std11（gcc-15 的 gnu23）

**问题**：gcc-15 编译内核，`arch/x86/realmode/rm`、`boot/compressed`、`efi/libstub` 三处**编译失败**。

**为什么**：gcc-15 把默认 C 标准从 gnu17 升级到 **gnu23**，`false`/`bool` 被当关键字，与内核源码冲突。

**解决**：`scripts/cc-std11` 包装器强制 gnu11：

```sh
exec "${REAL_CC:-gcc}" -std=gnu11 "$@"
```

**结论**：编译通过。

---

## 3. 集成 SukiSU Ultra（为什么 nongki + 手动 hook）

### 3.1 为什么用 nongki 分支

BlissOS 16.9.7 是**非 GKI**，SukiSU Ultra 的 `main` 分支**不支持非 GKI 构建**，必须用 `nongki`：

```sh
curl -LSs "https://raw.githubusercontent.com/SukiSU-Ultra/SukiSU-Ultra/main/kernel/setup.sh" | bash -s nongki
```

### 3.2 为什么用「手动 hook」而不是 KPROBES

KPROBES 钩子**仅 GKI 2.0（5.10+）可用**，非 GKI 只能**手动 hook**（`CONFIG_KSU_MANUAL_HOOK=y`），
且钩子保护要用 `#ifdef CONFIG_KSU_MANUAL_HOOK`（而非 `#ifdef CONFIG_KSU`）。

---

## 4. 内核配置（为什么这些 CONFIG）

把 `configs/blissos-sukisu.conf` 追加到 defconfig：

| CONFIG | 为什么 |
|---|---|
| `CONFIG_KSU=y` | 启用 SukiSU |
| `CONFIG_KSU_MANUAL_HOOK=y` | 非 GKI 手动 hook（见 §3.2） |
| `CONFIG_KPROBES=y` | 手动 hook 依赖 |
| `CONFIG_KALLSYMS=y` + `CONFIG_KALLSYMS_ALL=y` | 非 GKI 使用 KPM 需要 |

**额外注意**：SukiSU 主号须显式钉 **41049**。原因是 Kbuild 里
`KSU_VERSION := $(if $(LOCAL_COUNT), expr 40000 + $(LOCAL_COUNT) - 2815, 13000)`，
`LOCAL_COUNT` 取不到就 fallback 成 `13000`（那是 SukiSU 不是 Ultra）。

---

## 5. 编译（核心：为什么必须同源）

### 5.1 为什么模块 CRC 会失配（问题的根源）

**现象**：刷入新内核后画面冻在 logo，`dmesg` 报
`disagrees about version of symbol module_layout` **480 条**。

**为什么**：两个原因叠加——

1. **编译器不同**（官方 clang-17 vs 我们 gcc）；
2. **SukiSU 改了 `struct module`** → `module_layout` CRC 变。

于是官方 3645 个 `.ko` 与新内核 CRC 对不上 → **i915 拒载** → 无 `/dev/dri/card0` →
SurfaceFlinger 无显示器 → 卡 logo。

### 5.2 为什么必须「一条命令同源编译」

```sh
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

内核与模块**同一编译器、同一源码树、同一条命令**编译，CRC 天然一致。

**结论**：`disagrees about version` 从 **480 → 0**。

### 5.3 为什么不能用 insmod_force / 不能全内置

- **insmod_force**：绕过 CRC 校验强载模块，会**掩盖病根**、运行时随机崩溃 → 不用；
- **全内置**（`=m` 全转 `=y`）：互斥选项冲突、内核爆炸、实测**全内置黑屏** → 保持 3375 `=m` / 2624 `=y`。

---

## 6. 产物与校验

| 产物 | 路径 | 用途 |
|---|---|---|
| 内核 | `arch/x86/boot/bzImage` | 发行版 `kernel.img`（本仓库 Release） |
| 模块 | 同源自编 3562 个 `.ko` | 配套驱动模块仓库 |

**校验（结论一致性）**：

```sh
dmesg | grep -c "disagrees about version"   # 期望 0（历史 480 → 0）
ls /dev/dri/card0                            # 存在 = i915 正常
```

---

## 7. 打包刷入（第三方怎么用）

### 7.1 获取产物

- 内核：本仓库 Release 的 `kernel.img`（15.1 MB）；
- 模块：[sukisu-ultra-blissos-driver-modules](https://github.com/lin2832286cat/sukisu-ultra-blissos-driver-modules) Release 的 `modules-*.tar.gz`。

### 7.2 替换到系统

1. 用 `kernel.img` 替换 ISO / 系统镜像中的 `kernel` 文件；
2. 解包模块 tar.gz，替换系统镜像 `/system/lib/modules/` 的模块集；
3. 刷入系统。

### 7.3 管理器配对（关键）

- 安装 SukiSU Ultra 最新管理器；
- 确保 **UAPI 对齐**（红条只比 UAPI `-5`，不比主号）；
- UAPI 错配会导致 root 红条 + 蓝牙**同时失效**（bt-fix 在 boot-completed 阶段被 ksud 跳过）。

---

## 8. 完整因果链总结

```
换编译器 clang→gcc
  └─ gcc-15 gnu23 编译失败 → cc-std11（gnu11）→ 通过

集成 SukiSU（改 struct module）
  └─ 非 GKI → nongki 分支 + 手动 hook

「换编译器」+「改 struct」叠加
  └─ 模块 CRC 失配（480 条）→ i915 拒载 → 卡 logo
        └─ 同源编译（一条命令）→ 480 → 0
        └─ 拒绝 insmod_force + 拒绝全内置

最终成果：
  · 内核 6.1.112-gloria-xanmod1 编译成功
  · kernel.img 发行版 + 3562 个配套模块
  · root 正常 + 蓝牙正常（UAPI 对齐）
  · i915 正常接管显示，不再卡 logo
```

---

## 相关文档

- [问题与解决方案全记录](problems-and-solutions.md) — 全程每个问题的现象/根因/解决/结论
- [集成详解](integrate.md) — 分支 / hook / KPM / 版本号机制
- [踩坑排查](troubleshooting.md) — 5 个坑的快速定位
