# SukiSU Ultra 集成详解

> 记录 SukiSU Ultra 集成到非 GKI 内核的关键决策点。

---

## 1. 分支选择

SukiSU Ultra 的 `kernel/setup.sh` 支持多分支：

| 分支 | 用途 |
|---|---|
| `main` | 一般单独用于 LKM 构建，**不支持非 GKI 设备构建** |
| `nongki` | **支持非 GKI 设备构建**（本项目用这个） |
| `builtin` | GKI/非 GKI 构建，可选 susfs 支持 |
| `susfs-main` 等 | 已集成 susfs，支持非 GKI |

BlissOS 16.9.7 是非 GKI 内核，**必须用 `nongki` 或 `susfs-*` 分支**，不能用 `main`。

---

## 2. Hook 方法

非 GKI 内核的 hook 方法只有**手动钩子（Manual hook）**，KPROBES 钩子仅 GKI 2.0（5.10+）可用。

| Hook | 适用 | 配置 |
|---|---|---|
| Syscall hook | GKI 2.0（5.10+）LKM | `CONFIG_KSU_SYSCALL_HOOK=y` + `CONFIG_KPROBES=y` |
| **Manual hook** | **非 GKI（本项目）** | **`CONFIG_KSU_MANUAL_HOOK=y`** |

> 注意：使用手动 hook 时，钩子保护要用 `#ifdef CONFIG_KSU_MANUAL_HOOK` 而非 `#ifdef CONFIG_KSU`。

---

## 3. KPM 支持（可选）

- 需 `CONFIG_KPM=y`；
- 非 GKI 设备还需 `CONFIG_KALLSYMS=y` 和 `CONFIG_KALLSYMS_ALL=y`；
- 部分 4.19 以下内核还需向后移植 `set_memory.h` 头文件。

---

## 4. 版本号机制（最关键）

SukiSU 版本号分「主号」和「UAPI」两部分，二者作用不同：

| 字段 | 示例 | 作用 |
|---|---|---|
| 主号 | `41049` / `13000` | ksud 要求 ≥ 内核版本 |
| **UAPI** | `41049-5` 里的 `-5` | **红条（版本不匹配提示）只比这个** |

**Kbuild 算式（元凶）**：

```
KSU_VERSION := $(if $(LOCAL_COUNT), expr 40000 + $(LOCAL_COUNT) - 2815, 13000)
```

`LOCAL_COUNT` 取不到就 fallback 成 `13000`（那是 SukiSU 不是 Ultra），所以必须**显式钉 41049**。

---

## 5. UAPI 错配的连锁后果

当 UAPI 错配时，logcat 会打：

```
UAPI version mismatch: kernel=5, ksud=6 ... skip on_services / skip on_boot_completed
```

后果是 **root 红条 + 蓝牙同时失效**——因为 bt-fix 脚本在 `boot-completed` 阶段「开 radio」被 ksud 跳过。**红条与蓝牙是同一个病根**，排查时先查 UAPI。
