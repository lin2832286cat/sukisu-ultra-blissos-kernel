# SukiSU Ultra 内核 6.1.112-gloria-xanmod1（BlissOS 16.9.7）

BlissOS 16.9.7（Android 13，非 GKI）定制内核，集成了 SukiSU Ultra（KernelSU 社区增强分支）。

## 内核信息

| 项 | 值 |
|---|---|
| 内核版本 | 6.1.112-gloria-xanmod1 |
| Root 方案 | SukiSU Ultra（主号 41049 / UAPI 6） |
| 编译工具链 | gcc + cc-std11（gnu11 包装器） |
| 目标系统 | BlissOS 16.9.7（20241011 构建，Android 13 x86_64） |
| 构建日期 | 2026-11-07 |

## 修补内容（详细）

### 1. Root 方案：KernelSU → SukiSU Ultra

原版 BlissOS 16.9.7 使用 KernelSU + 旧管理器。本内核替换为 **SukiSU Ultra**（KernelSU 社区增强分支）：

- 恢复对**非 GKI 内核**的支持（KernelSU 官方自 v1.0 起放弃非 GKI）；
- 内置 KPM（Kernel Patch Modules）+ Zygisk（NyaZygisk）+ Magic Mount；
- 手动 hook 方式（`CONFIG_KSU_MANUAL_HOOK=y`，非 GKI 默认）。

### 2. 模块 CRC 同源修复（关键）

**问题**：官方内核用 clang-17 编译，重编用 gcc，且 SukiSU 补丁改了 `struct module` → 模块 `module_layout` CRC 失配，报 **480 条** `disagrees about version`，导致 i915 拒载、SurfaceFlinger 无显示器、画面卡在 initrd logo。

**修复**：
- `bzImage modules` 一条命令同源一次完成；
- 不把 `=m` 全转 `=y`（保持 3375 `=m` / 2624 `=y`）；
- 模块改用同源自编 3553 个 `.ko`；
- `uname` 锁定 `6.1.112-gloria-xanmod1` 零偏差。

**结果**：`disagrees about version` 从 **480 → 0**。

### 3. gcc-15 gnu23 编译兼容

gcc-15 默认 `-std=gnu23` 把 `false`/`bool` 当关键字，导致 `arch/x86/realmode/rm`、`boot/compressed`、`efi/libstub` 三处编译失败。用 `cc-std11` 包装器强制 gnu11 解决。

### 4. SukiSU 版本号 / UAPI 修复

- Kbuild 的 `KSU_VERSION` 算式在 `LOCAL_COUNT` 取不到时 fallback 成 13000（SukiSU 而非 Ultra），故**显式钉主号 41049**；
- 红条只比 UAPI（`41049-5` 的 `-5`），不比主号；
- UAPI 错配会导致 ksud 跳过 boot 阶段 → root 红条 + 蓝牙同时失效，本内核 UAPI 与 ksud 对齐（UAPI 6）。

## 校验

- 模块 CRC：`disagrees about version` = 0（历史从 480 降为 0）；
- 内核版本：`6.1.112-gloria-xanmod1` 零偏差；
- 架构：x86_64。

## 使用说明

- 文件：`bzImage`（15.1 MB），替换 ISO/系统镜像中的 `kernel` 文件；
- 配套模块需用**同源自编的 `.ko`**（不可混用官方模块）；
- 管理器需安装 SukiSU Ultra 最新版，并确保 UAPI 对齐。

## 关联仓库

- [sukisu-ultra-kernel](https://github.com/lin2832286cat/sukisu-ultra-kernel)（本仓库）
- [BlissOS 16.9.7 Next](https://github.com/lin2832286cat/BlissOS-16.9.7-Next)
- [bliss-base](https://github.com/lin2832286cat/bliss-base)
