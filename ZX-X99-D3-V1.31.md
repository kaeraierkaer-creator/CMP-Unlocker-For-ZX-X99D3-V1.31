# ZX-X99 D3 V1.31 — CMP 40HX 8 GB ReBAR 适配

本分支基于 [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0，只为 **ZX-X99 D3 V1.31** 主板上的 CMP 40HX 增加 8 GB ReBAR 的选址适配。沿用原仓库的 MIT 许可证；原作者与本分支作者均与 NVIDIA 无隶属关系。

## 这块板子的情况

| 项目 | 值 |
|---|---|
| 主板 | ZX-X99 D3 V1.31 |
| 显卡 | NVIDIA CMP 40HX 8 GB（`10de:1f0b`） |
| 工具 | CMP40HX-Windows v3.1.0 |

这与 CPU 型号无关；关键是主板的 MMIO 窗口。BIOS 设置如下：

| BIOS 项 | 值 |
|---|---|
| Above 4G Decoding | Enabled |
| Re-Size BAR Support | Enabled |
| CSM | Disabled |
| Secure Boot | Disabled |
| MMIO High Base | **1T** |
| MMIO High Size | **256G** |

别的板子、或者 MMIO 窗口不一样的设置，不保证能用。

## 改了哪里

1. `windows/efi-rust/core/src/rebar.rs` 的 `choose_window()`：

   ```rust
   // 原版
   let anchor = io.memory_top().max(0x100000000);
   // 本分支
   let anchor = io.memory_top().max(0x10000000000);
   ```

2. `windows/tools/unlock40x/unlock40x_v70.c` 同步同一个 1 TiB 锚点，让 Rust 的 C/Rust 对照测试保持一致：

   ```c
   if (anchor < 0x10000000000ULL)
       anchor = 0x10000000000ULL;
   ```

3. `windows/tools/inst40hx/efi_upgrade_test.go` 把嵌入 EFI 的固定哈希从原版 `d38e…e8f0` 改成补丁版 `872d…4519`（否则单元测试会认为嵌入的 EFI 不是预期的）。

4. `windows/tools/inst40hx/embed/40HXUNLK.EFI` 换成补丁版 EFI（安装器实际嵌入的就是这个文件）。

5. 新增 `windows/tools/fix-40hx-boot-entry.ps1`：修复本主板上安装器注册的“无效 BCD 克隆项”，创建一个真正的 UEFI 固件启动项 `40HX Unlock`，并把它排到 `BootOrder` 第一位。

改动之外，算力、Gen3、RT 等逻辑与原作者的 v3.1.0 相同。源码里只改了 1 TiB 锚点常量；本仓库嵌入的 EFI 由 GitHub Actions 用修改后的源码重建（`872D…4519`），不是手动改字节的试验版。

- 原版 v3.1.0 EFI：`D38EFFEE0A36E674778C3251F19492B3DFCB5D08E06911FE421BB06A6620E8F0`（431104 字节）
- 补丁版 EFI：`872D75A6F21BD3D02DE867318FFFD76EC8EB28C6386C496C5CCF7F758E134519`（431104 字节）

## 为什么原版不行

原作者的解锁工具里，EFI 从“UEFI 内存映射顶端”开始，按 8 GiB 对齐寻找 8 GiB BAR1 + 32 MiB BAR3 的窗口；在这块板子上，它算出的位置是 72 GiB 附近（`0x1200000000`）。这块主板的 64 位 MMIO 高位窗口却在 1 TiB 起（`0x10000000000`，256 GiB 大小）。把 BAR1 放到 72 GiB 后，那段地址不在主板的 MMIO 窗口里，显存读回全是 `0xFFFFFFFF`，EFI 报 `ApertureRejected` 并自动回滚，BAR1 仍是 64 MiB。

最小锚点改为 1 TiB 后，EFI 可直接在这个高位窗口选址，日志为：

```
CMPUNLOCKER-REBAR: RESULT Active BAR1=0000010000000000 BAR3=0000010200000000 LIMIT=0000010201ffffff attempt=0
```

## 验证结果

- Windows 的 64 位内存资源显示 BAR3 位于 `0x10200000000`（1 TiB + 8 GiB），说明 8 GiB 窗口已生效
- GPU-Z：`Resizable BAR = Enabled`，`BAR1 = 8192 MB`
- 40HXCheck：`ReBAR ✓ 已启用 (BAR1 8 GB)`；算力满血（WMMA FP16 约 49.9 TFLOPS、dp4a 约 24.6 TOPS）；PCIe Gen3 8.0 GT/s x16

## 怎么开启

1. 使用本分支源码构建的安装包（或先装官方 v3.1.0，再换成本分支的嵌入 EFI）。
2. 在安装器勾选“实验性 ReBAR 地址重分配（8 GB BAR1）”，或以管理员运行 `40HXInstaller.exe -rebar`。
3. 确认 ESP 的 `\EFI\40HX\REBAR.CFG` 内容为 `CMP40HX_REBAR_V1=1`。
4. 以管理员身份运行启动项修复脚本（见下一节），然后冷重启，开机时由 `40HX Unlock` 执行解锁。
5. 进入 Windows 后运行 `40HXCheck.exe` 确认 ReBAR 已启用、BAR1 为 8 GB。

## 启动项修复：`windows/tools/fix-40hx-boot-entry.ps1`

在这块板上，原作者的 v3.1.0 安装器用 `bcdedit` 注册的 `40HX Unlock` 只是一个“BCD 克隆项”，没有生成真正的 UEFI `Boot####` 变量，所以 BIOS 启动菜单里看不到它，冷启动也不会跑解锁。

本分支附带一个脚本修这个问题。**装完工具后、重启前**，以管理员身份打开 PowerShell，在仓库根目录（下载的发布 zip 里就是解压目录根）运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\tools\fix-40hx-boot-entry.ps1
```

脚本会：

- 检查 ESP 上的 `\EFI\40HX\40HXUNLK.EFI`（并提示是否为 1T 补丁版，哈希 `872D…4519`）；
- 删除安装器留下的“Windows Boot Manager”类型的无效 `40HX Unlock` 克隆项；
- 直接写入一个真正的 UEFI `Boot####` 固件启动项：描述 `40HX Unlock`，设备为 EFI 系统分区，路径 `\EFI\40HX\40HXUNLK.EFI`；
- 把它放到 `BootOrder` 第一位，并打印最终结果。

脚本不会重启电脑。

## 风险与回滚

- 这是实验性的 PCIe 地址窗口改动；只在本主板 + 上述 BIOS 设置下验证。
- 解锁是易失性的：每次冷启动/断电后都要由 `40HX Unlock` 重新执行。清 CMOS 后要重设上面的 BIOS 项。
- 如果改错导致异常，请恢复 BIOS 默认值并从 Windows Boot Manager 启动；不要在其它主板上套用本补丁。
- 本分支的修改按原项目的 MIT 许可证发布，风险自担。
