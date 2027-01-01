# 问题与解决方案全记录

> 记录 SukiSU Ultra 内核重构过程中**遇到的每一个问题**的解决方案、结论与最终成果。
> 按「现象 → 根因 → 解决 → 结论」四段式展开，全部来自真机实证。

---

## 1. 三层版本号体系（所有坑的根源）

SukiSU 版本号分三层，历史上在「主号」上连错两次才认清：

| 层 | 示例 | 谁在比 |
|---|---|---|
| 主号 | `41049` / `13000` | ksud 要求 ≥ 内核版本 |
| 版本串 | `v4.2.1-SukiSU-Ultra` | 人工核对 |
| **UAPI** | `41049-5` 里的 `-5` | **红条只比这个** |

**元凶（Kbuild 算式）**：

```
KSU_VERSION := $(if $(LOCAL_COUNT), expr 40000 + $(LOCAL_COUNT) - 2815, 13000)
```

`LOCAL_COUNT` 取不到就 fallback 成 `13000`（那是 SukiSU 不是 Ultra），所以必须**显式钉 41049**。

**结论**：红条只比 UAPI、不比主号；主号 fallback 陷阱必须显式规避。

---

## 2. 编译篇 9 个坑

### 坑 2.1 源码树（换 main 树）

- **现象**：某个分支编译/集成有问题；
- **解决**：换 main 树；
- **红利**：`Module.symvers` md5 完全不变 → **3553 个模块一个都不用重编**，编译只需 3 分 38 秒。

### 坑 2.2 版本号（三层版本号）

见 §1，主号显式钉 41049。

### 坑 2.3 编译器（clang vs gcc + cc-std11）

- **根因**：官方内核 `jack@orion` 用 clang-17.0.4，重编用 gcc-15；gcc-15 默认 `-std=gnu23` 把 `false`/`bool` 当关键字；
- **现象**：`arch/x86/realmode/rm`、`boot/compressed`、`efi/libstub` 三处编译失败；
- **解决**：`scripts/cc-std11` 包装器强制 gnu11。

### 坑 2.4 vermagic（误判）

- **现象**：怀疑是 vermagic 导致模块拒载；
- **结论**：排查后排除，**真凶是模块 CRC**（见 2.7）。

### 坑 2.5 构建中断（gnu23 三处失败）

同 2.3，`cc-std11` 解决。

### 坑 2.6 全内置黑屏

- **现象**：把 `=m` 全转 `=y`（allyesconfig 全内置）后黑屏、可能不开机；
- **根因**：互斥选项冲突 / 内核爆炸；
- **解决**：**保持 `=m` 不全转 `=y`**（3375 `=m` / 2624 `=y`），核心驱动内置作双保险。

### 坑 2.7 模块 CRC 失配（最关键）

- **现象**：画面冻在 initrd logo，`disagrees about version of symbol module_layout` 报 **480 条**；
- **根因**：官方 clang-17 vs 重编 gcc，且 SukiSU 补丁改了 `struct module` → `module_layout` CRC 变 → 官方 3645 个 `.ko` 拒载 → i915 拒载 → 无 `/dev/dri/card0` → SurfaceFlinger 无显示器；
- **解决**：`bzImage modules` 一条命令同源一次完成 + 同源自编 3553 个 `.ko`；
- **结论**：`disagrees about version` 从 **480 → 0**。

### 坑 2.8 x86 hook（手动 hook）

- **根因**：非 GKI 内核 KPROBES 钩子不可用（仅 GKI 2.0 5.10+）；
- **解决**：非 GKI 用**手动 hook**，`CONFIG_KSU_MANUAL_HOOK=y`，钩子保护用 `#ifdef CONFIG_KSU_MANUAL_HOOK`（而非 `#ifdef CONFIG_KSU`）。

### 坑 2.9 验证指标（别用错）

- **误区**：数 `KernelSU` 字符串（有 436 次）——**毫无区分力**（SukiSU 是 KernelSU 分支，目录就叫 `drivers/kernelsu`）；
- **正确**：`com.sukisu.ultra` 命中 3 次 / `me.weishu.kernelsu` 0 次 + vmlinux 里 `v4.2.1` 命中 1 次、`v4.2.0` 命中 0 次。

---

## 3. 模块篇（3553 个同源模块）

- 官方模块 3645 个 + `insmod_force` 强载 → 与新内核 CRC 失配；
- 改为**同源自编 3553 个 `.ko`**，与内核同一源码树、同一编译器编译，CRC 天然一致。

---

## 4. 管理器配对篇 6 个坑

内核刷对之后，管理器层还有 6 个配对坑，任一错配导致 root 失效或蓝牙失效：

1. ksud 版本；
2. UAPI；
3. 安装位置；
4. native 库；
5. packages 事故；
6. initrd 开关。

**关键认知**：UAPI 错配时 logcat 打
`UAPI version mismatch: kernel=5, ksud=6 ... skip on_services / skip on_boot_completed`
→ ksud 跳过 boot 阶段 → bt-fix 在 boot-completed 阶段「开 radio」被跳过 → **红条与蓝牙同时挂（同一病根）**。

---

## 5. 功能项结论（含确认的死路）

| 功能 | 结论 |
|---|---|
| KPM | ✅ 可用（`CONFIG_KPM=y` + 非 GKI 需 `CONFIG_KALLSYMS=y` + `KALLSYMS_ALL=y`） |
| SUSFS | ❌ 死路（main/builtin 两分支 `susfs_extension.c` 都是 49/52 行 stub，真项目 Non-GKI 分支停更） |
| USB WiFi | ❌ 死路（`a69c:5722` AICSemi 三处都无驱动） |
| Metamodule | ❌ 不适用（Ultra 自带挂载引擎） |

---

## 6. 铁律清单

1. `bzImage modules` 一条命令同源一次完成；
2. 不要把 `=m` 全转 `=y`；
3. `uname` 锁定零偏差（`6.1.112-gloria-xanmod1`）；
4. SukiSU 主号显式钉 41049；
5. UAPI 与 ksud 一致（红条只比 UAPI）；
6. 验证指标用 `com.sukisu.ultra`，不用 `KernelSU` 字符串计数；
7. 模块用同源自编 `.ko`，不混用官方模块；
8. 非 GKI 用手动 hook（`CONFIG_KSU_MANUAL_HOOK=y`）；
9. 不投入死路（SUSFS / USB WiFi / Metamodule）。

---

## 7. 快速排障表

| 症状 | 原因 | 一条验证命令 | 修法 |
|---|---|---|---|
| 卡 logo / 图形未接管 | 模块 CRC 失配 → i915 拒载 | `dmesg \| grep -c "disagrees"` | 同源一次编译 |
| 编译三处失败 | gcc-15 gnu23 | `gcc --version` | 用 cc-std11 |
| 红条 + 蓝牙同挂 | UAPI 错配 | `logcat \| grep "UAPI version mismatch"` | 钉 41049 + 对齐 UAPI |
| 全内置黑屏 | `=m` 全转 `=y` | 检查 defconfig | 保持 `=m` |
| 验证分不清 Ultra/SukiSU | 数错字符串 | `strings vmlinux \| grep -c com.sukisu.ultra` | 用正确指标 |

---

## 最终成果

- 内核 `6.1.112-gloria-xanmod1` 成功编译（x86_64）；
- SukiSU Ultra 集成成功（主号 41049 / UAPI 6）；
- 模块 CRC `disagrees` 从 480 → 0，i915 正常接管显示；
- root 正常 + 蓝牙正常（UAPI 对齐后红条与蓝牙同源修复）。
