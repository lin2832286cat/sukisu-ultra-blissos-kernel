# 构建过程（完整版）

> 目标内核：BlissOS 16.9.7 的 `6.1.112-gloria-xanmod1`（非 GKI）。
> 本文是从零到可刷入内核的完整构建流程。

---

## 1. 环境准备

- 内核源码树：BlissOS 16.9.7 对应的 `6.1.112-gloria-xanmod1` 源码；
- 编译器：gcc（本项目用 gcc-15），并准备 `cc-std11` 包装器（见下文坑 2）；
- 集成脚本：SukiSU Ultra 的 `kernel/setup.sh`。

---

## 2. 集成 SukiSU Ultra

```sh
# 非 GKI 内核使用 nongki 分支
bash scripts/integrate-sukisu.sh nongki
```

或直接：

```sh
curl -LSs "https://raw.githubusercontent.com/SukiSU-Ultra/SukiSU-Ultra/main/kernel/setup.sh" | bash -s nongki
```

---

## 3. 内核配置（defconfig）

把 `configs/blissos-sukisu.conf` 的配置片段追加到 defconfig：

```
CONFIG_KSU=y
CONFIG_KSU_MANUAL_HOOK=y   # 非 GKI 默认 hook 方法
CONFIG_KPROBES=y
CONFIG_KALLSYMS=y
CONFIG_KALLSYMS_ALL=y      # KPM 需要
```

> 关键：SukiSU 主号须显式钉 `41049`（Kbuild 算式 `LOCAL_COUNT` 取不到会 fallback 13000）。

---

## 4. 编译（一条命令同源一次完成）

```sh
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

**铁律**：
1. `bzImage` 与 `modules` 必须**同一条命令**完成；
2. **不要把 `=m` 全转 `=y`**（保持 3375 个 `=m` / 2624 个 `=y`）；
3. `uname` 锁定 `6.1.112-gloria-xanmod1` **零偏差**。

---

## 5. 产物与校验

| 产物 | 路径 |
|---|---|
| 内核 | `arch/x86/boot/bzImage` |
| 模块 | 同源自编 3553 个 `.ko`（不用官方 3645 个 + `insmod_force`） |

校验模块 CRC 归零：

```sh
dmesg | grep -c "disagrees about version"
# 期望输出：0（历史上从 480 → 0）
```

---

## 6. 打包刷入

1. 用 `bzImage` 替换 ISO/系统的 `kernel`；
2. 用同源自编 `.ko` 替换系统镜像内的官方模块集；
3. 刷入后验证 root 与蓝牙（两者同源，见 troubleshooting 坑 3）。
