# SukiSU Ultra 内核 — BlissOS 16.9.7（非 GKI）重构

基于 [SukiSU Ultra](https://github.com/SukiSU-Ultra/SukiSU-Ultra)（KernelSU 社区增强分支），
为 **BlissOS 16.9.7（Android 13，非 GKI 内核 `6.1.112-gloria-xanmod1`）** 重构的内核 root 方案。

> 本文记录「如何实现（构建过程）」与「如何完善（踩坑与结论）」的完整链路。

---

## 1. 为什么用 SukiSU Ultra

| 对比 | 原版 KernelSU | SukiSU Ultra |
|---|---|---|
| 非 GKI 支持 | 官方自 v1.0 起**放弃非 GKI** | **恢复非 GKI 支持** |
| 模块系统 | OverlayFS | Magic Mount |
| 隐藏能力 | 需 ZygiskNext | **内置 Zygisk（NyaZygisk）** |
| 内核补丁 | 无 | **内置 KPM**（Kernel Patch Modules） |

BlissOS 16.9.7 是**非 GKI 内核**，原版 KernelSU 对非 GKI 支持有限，故替换为 SukiSU Ultra。

---

## 2. 构建过程（如何实现）

### 2.1 集成 SukiSU

在内核源码根目录执行（非 GKI 分支）：

```sh
curl -LSs "https://raw.githubusercontent.com/SukiSU-Ultra/SukiSU-Ultra/main/kernel/setup.sh" | bash -s nongki
```

### 2.2 手动 hook（非 GKI 必需）

非 GKI 内核的默认 hook 方法是**手动钩子**，需在 defconfig 开启：

```
CONFIG_KSU_MANUAL_HOOK=y
CONFIG_KPROBES=y
CONFIG_KALLSYMS=y
CONFIG_KALLSYMS_ALL=y        # 非 GKI 使用 KPM 需要
```

### 2.3 内核编译（一条命令同源）

```sh
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

- `cc-std11` 是 gnu11 包装器（见坑 2）；
- **`bzImage` 与 `modules` 必须同一条命令一次完成**（见坑 1 结论）。

---

## 3. 踩坑与结论（如何完善）

### 坑 1：模块 CRC 失配 → 卡 logo（实为图形未接管）

**现象**：画面冻在 initrd logo，`disagrees about version of symbol module_layout` 报 **480 条**。

**根因**：官方内核是 `jack@orion` 用 **clang-17.0.4** 编的；重编用 **gcc**，且 SukiSU 补丁改了
`struct module` → `module_layout` 的 CRC 变了 → 官方 3645 个 `.ko` 与新内核 CRC 不匹配 →
**i915 拒载** → 无 `/dev/dri/card0` → SurfaceFlinger 无显示器。

**解决（铁律 1、2）**：
1. `bzImage modules` **一条命令同源一次完成**（同编译器 + 同源码树）；
2. **不要把 `=m` 全转 `=y`**（保持 3375 个 `=m` / 2624 个 `=y`）；
3. 模块改用**同源自编 3553 个 `.ko`**（不用官方 3645 个 + `insmod_force` 强载）；
4. `uname` 锁定 `6.1.112-gloria-xanmod1` 零偏差。

**结果**：`disagrees about version` 从 **480 → 0**。

### 坑 2：gcc-15 默认 `-std=gnu23` 导致编译失败

gcc-15 默认 C 标准是 gnu23，把 `false`/`bool` 当关键字，导致
`arch/x86/realmode/rm`、`boot/compressed`、`efi/libstub` 三处编译失败。

**解决**：用 `/root/cc-std11` 包装器强制 gnu11。

### 坑 3：SukiSU 版本号 / UAPI —— 红条只比 UAPI，不比主号

| 字段 | 示例 | 作用 |
|---|---|---|
| 主号 | `41049` / `13000` | ksud 要求 ≥ 内核版本 |
| **UAPI** | `41049-5` 里的 **`-5`** | **红条只比这个** |

- Kbuild 算式是元凶：`KSU_VERSION := $(if $(LOCAL_COUNT), expr 40000 + $(LOCAL_COUNT) - 2815, 13000)`
  —— `LOCAL_COUNT` 取不到就 fallback 成 `13000`（那是 SukiSU 不是 Ultra），所以必须**显式钉 41049**。
- v10/v11 反复改主号 `41049↔40994` 全无效，因为红条只比 UAPI、与主号无关。
- **UAPI 错配的连锁后果**：logcat 打
  `UAPI version mismatch: kernel=5, ksud=6 ... skip on_services / skip on_boot_completed`
  → ksud 跳过 boot 阶段 → bt-fix 在 boot-completed 阶段「开 radio」被跳过 → **红条与蓝牙同时挂**（同一病根）。

### 坑 4：管理器配对 6 个坑

内核刷对之后，管理器层还有 6 个配对坑：ksud 版本、UAPI、安装位置、native 库、
packages 事故、initrd 开关。任一错配都会导致 root 失效或蓝牙失效。

---

## 4. 结论（铁律）

1. **`bzImage modules` 一条命令同源一次完成**；
2. **不要把 `=m` 全转 `=y`**；
3. **`uname` 锁定零偏差**；
4. **SukiSU 主号显式钉 41049，UAPI 必须与 ksud 一致**（红条只比 UAPI）；
5. **UAPI 错配 = 红条 + 蓝牙同时挂**，先查 UAPI 再看蓝牙。

---

## 5. 许可证

- `kernel/` 目录：GPL-2.0-only（继承 KernelSU/SukiSU）；
- 其余部分：GPL-3.0-or-later。

## 6. 上游

- [SukiSU Ultra](https://github.com/SukiSU-Ultra/SukiSU-Ultra)（KernelSU 社区增强分支）
- [KernelSU](https://github.com/tiann/KernelSU)
