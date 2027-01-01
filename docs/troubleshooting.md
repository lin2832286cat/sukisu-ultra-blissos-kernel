# 踩坑排查（完整版）

> 按「现象 → 根因 → 定位 → 解决」逐条记录本项目踩过的坑。

---

## 坑 1：模块 CRC 失配 → 卡 logo（实为图形未接管）

### 现象
画面冻在 initrd logo，系统实际已启动但**显示器未被接管**。

### 根因
```
dmesg: disagrees about version of symbol module_layout  （报 480 条）
```

- 官方内核是 `jack@orion` 用 **clang-17.0.4** 编的；
- 重编用 **gcc**，且 SukiSU 补丁改了 `struct module` → `module_layout` 的 CRC 变了；
- 官方 3645 个 `.ko` 与新内核 CRC 不匹配 → **i915 拒载** → 无 `/dev/dri/card0` →
  SurfaceFlinger 无显示器 → 画面冻在 logo。

### 定位
```sh
dmesg | grep -c "disagrees about version"   # 非 0 即命中
ls /dev/dri/card0                            # 不存在即 i915 拒载
```

### 解决
1. `bzImage modules` 一条命令同源一次完成；
2. 不把 `=m` 全转 `=y`（保持 3375 `=m` / 2624 `=y`）；
3. 模块改用同源自编 3553 个 `.ko`；
4. `uname` 锁 `6.1.112-gloria-xanmod1` 零偏差。

**结果**：`disagrees about version` 从 **480 → 0**。

---

## 坑 2：gcc-15 默认 `-std=gnu23` 导致编译失败

### 现象
```
arch/x86/realmode/rm / boot/compressed / efi/libstub 三处编译失败
```

### 根因
gcc-15 默认 C 标准是 gnu23，把 `false`/`bool` 当关键字。

### 解决
用 `scripts/cc-std11` 包装器强制 gnu11：

```sh
make CC=/root/cc-std11 HOSTCC=/root/cc-std11 bzImage modules
```

---

## 坑 3：SukiSU 版本号 / UAPI —— 红条只比 UAPI

### 现象
管理器红条（版本不匹配），且**蓝牙同时失效**。

### 根因
- 红条只比 UAPI（`41049-5` 的 `-5`），**不比主号**；
- 主号被 Kbuild 算式 fallback 成 13000（SukiSU 而非 Ultra）。

### 定位
```sh
logcat | grep "UAPI version mismatch"
# kernel=5, ksud=6 ... skip on_services / skip on_boot_completed
```

### 解决
1. 主号显式钉 `41049`；
2. UAPI 与 ksud 对齐。

**关键认知**：UAPI 错配 = root 红条 + 蓝牙同时挂（bt-fix 在 boot-completed 开 radio 被 ksud 跳过）。

---

## 坑 4：管理器配对 6 个坑

内核刷对之后，管理器层还有 6 个配对坑，任一错配都会导致 root 失效或蓝牙失效：

1. ksud 版本；
2. UAPI；
3. 安装位置；
4. native 库；
5. packages 事故；
6. initrd 开关。

---

## 坑 5：重装后补丁丢失（initrd 覆盖）

### 现象
重装系统后 root/补丁全部失效，启动盘零日志。

### 根因
重装用原厂 ISO 把 `initrd_a.img` 覆盖回 stock，手动补丁只活在「手动覆盖」层，
安装器不会把补丁带进装好的系统。

### 教训
安装器必须把定制 kernel/initrd 作为**安装产物**写进去，而非事后手动覆盖。
