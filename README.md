# CMP 40HX Windows ReBAR — ZX-X99 D3 V1.31 Edition

[简体中文](#简体中文) | [English](#english)

> 本仓库是 [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0 的非官方派生版本，仅面向 **Windows 10/11（UEFI/GPT）**。
> Unofficial fork of [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0 for **Windows 10/11 (UEFI/GPT)** only.
> 目标硬件 / Target hardware: **ZX-X99 D3 V1.31 + Intel Xeon E5 v3 + NVIDIA CMP 40HX 8 GB**.

---

## 简体中文

### 这个版本解决了什么

上游 Rust EFI 的 ReBAR 选址会从 UEFI 内存映射顶端附近开始，在本机落在 72 GB 左右。但 ZX-X99 D3 V1.31 的 64 位 MMIO 高位窗口从 **1 TB** 开始（BIOS：`MMIO High Base=1T`、`MMIO High Size=256G`）。把 8 GB BAR1 放到 72 GB 后地址不可路由，EFI 报 `ApertureRejected`，BAR1 回退到 64 MB。

本分支只把选址最小锚点从 `0x100000000`（4 GiB）改成 `0x10000000000`（1 TiB），其余算力、Gen3、RT 解锁逻辑与上游相同。

### 本分支的改动

- `windows/efi-rust/core/src/rebar.rs`：ReBAR 选址最小锚点 4 GiB → 1 TiB
- `windows/tools/unlock40x/unlock40x_v70.c`：同步 C 参考实现的锚点
- `windows/tools/inst40hx/efi_upgrade_test.go`：同步嵌入 EFI 的固定校验哈希
- `windows/tools/inst40hx/embed/40HXUNLK.EFI`：补丁版 EFI（`872D…4519`）
- `windows/tools/fix-40hx-boot-entry.ps1`：修复本主板安装器生成的无效启动项
- 根 README 与发布包说明改为中英双语、Windows 专用

### 下载

在 [Releases](https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31/releases) 页面下载：

- `CMP40HX-Windows-v3.1.0-zx-x99.zip`
- `SHA256SUMS.txt`

在 PowerShell 里校验压缩包（与 `SHA256SUMS.txt` 中记录的值对比）：

```powershell
Get-FileHash .\CMP40HX-Windows-v3.1.0-zx-x99.zip -Algorithm SHA256
```

完整解压后，在解压目录运行 `.\verify_source.ps1` 可校验包内文件。

### 必需环境

- 主板：ZX-X99 D3 V1.31（SMBIOS 显示 ManBa 24）；CPU：Intel Xeon E5 v3
- 显卡：NVIDIA CMP 40HX 8 GB（`10de:1f0b`；没有显示输出，需要另接显示卡）
- Windows 10/11 x64，UEFI/GPT
- BIOS 设置：
  - Above 4G Decoding = **Enabled**
  - Re-Size BAR Support = **Enabled**
  - MMIO High Base = **1T**
  - MMIO High Size = **256G**
  - CSM = Disabled；Secure Boot = Disabled（EFI 未签名）；测试时建议关闭 Fast Boot

仅以上主板和 BIOS 设置验证过。

### 安装步骤

1. 完整解压 zip，确认包内有 `40HXInstaller.exe`、`40HXCheck.exe`、`fix-40hx-boot-entry.ps1`、`files\40HXUNLK.EFI`。
2. 以管理员运行 `40HXInstaller.exe`：
   - 升级时选择 Compute EFI；
   - 勾选 **Experimental ReBAR relocation (8 GB BAR1)**；也可以之后再以管理员运行 `40HXInstaller.exe -rebar` 开启。
3. 安装器会写入 `S:\EFI\40HX\REBAR.CFG`，内容应为 `CMP40HX_REBAR_V1=1`。
4. 重启**之前**，在解压目录用管理员 PowerShell 运行：

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   它会删除安装器留下的无效 BCD 克隆项，创建真正的 UEFI 启动项 `40HX Unlock` 并将其放到 `BootOrder` 第一位。脚本不会重启电脑。
5. **关机再开机**（冷启动），让 `40HX Unlock` 在 Windows 之前执行解锁。
6. 进入 Windows 后等约 15 秒（Gen3 登录任务），再以管理员运行 `40HXCheck.exe`。预期看到：
   - `Resizable BAR = Enabled`、`BAR1 = 8192 MB`；`40HXCheck` 显示 `ReBAR ✓ 已启用 (BAR1 8 GB)`
   - 算力满血、PCIe Gen3 x16（取决于平台和驱动）
   - EFI 日志包含 `CMPUNLOCKER-REBAR: RESULT Active BAR1=0000010000000000 BAR3=0000010200000000 ...`
7. GPU-Z 也应显示 Resizable BAR Enabled、BAR1 8192 MB。

### 常见问题

- **BIOS 启动菜单里看不到 40HX Unlock**：上游安装器写入的是 BCD 克隆项，不是真正的 UEFI 启动项。运行上面的 `fix-40hx-boot-entry.ps1`。
- **ReBAR 仍是 64 MB**：确认 BIOS 的四项设置、`REBAR.CFG=1`、ESP 上用的是补丁版 EFI（`872D…4519`），并且是冷启动经 `40HX Unlock` 启动。
- **脚本找不到 `S:\EFI\40HX\40HXUNLK.EFI`**：先安装本分支的解锁 EFI，或把 EFI 系统分区挂到 `S:` 后重试；脚本需要管理员权限。
- **每次冷启动后失效**：解锁是易失性的，每次冷启动或断电后都要由 `40HX Unlock` 重新执行。清 CMOS 后要重新设置 BIOS。

### 更多文档

- [`windows/README.md`](windows/README.md)：上游 Windows 详细指南（Secure Boot、恢复、日志等）
- [`ZX-X99-D3-V1.31.md`](ZX-X99-D3-V1.31.md)：本主板适配记录
- [`windows/FORK_CHANGES.md`](windows/FORK_CHANGES.md)：完整改动记录
- [`docs/licensing.md`](docs/licensing.md)：许可证与第三方声明

本说明仅覆盖 Windows。

### 许可证与风险

仓库遵循 MIT 许可证（[`LICENSE`](LICENSE)），并保留上游的第三方许可证与声明。本分支与 NVIDIA 及上游作者无隶属关系。修改 ReBAR 选址属于实验性硬件改动，仅在本主板 + 上述 BIOS 设置下验证；使用风险自负，不刷 VBIOS。

---

## English

### What this fork fixes

The upstream Rust EFI anchors the ReBAR search near the top of the UEFI memory map, which lands around 72 GB on this machine. The ZX-X99 D3 V1.31 puts its 64-bit MMIO high window at **1 TB** (`MMIO High Base=1T`, `MMIO High Size=256G`). A BAR1 placed at 72 GB is not routable there, so the EFI reports `ApertureRejected` and falls back to a 64 MB BAR1.

This fork raises the minimum anchor from `0x100000000` (4 GiB) to `0x10000000000` (1 TiB). Compute, Gen3 and RT unlock logic are otherwise the same as upstream.

### Changes in this fork

- `windows/efi-rust/core/src/rebar.rs`: ReBAR placement anchor 4 GiB → 1 TiB
- `windows/tools/unlock40x/unlock40x_v70.c`: same anchor in the C reference implementation
- `windows/tools/inst40hx/efi_upgrade_test.go`: updated pinned hash of the embedded EFI
- `windows/tools/inst40hx/embed/40HXUNLK.EFI`: patched EFI (`872D…4519`)
- `windows/tools/fix-40hx-boot-entry.ps1`: repairs the invalid boot entry written by the installer on this board
- Root README and release-package README rewritten as bilingual, Windows-only documentation

### Download

Get these from the [Releases](https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31/releases) page:

- `CMP40HX-Windows-v3.1.0-zx-x99.zip`
- `SHA256SUMS.txt`

Verify the archive in PowerShell against the value in `SHA256SUMS.txt`:

```powershell
Get-FileHash .\CMP40HX-Windows-v3.1.0-zx-x99.zip -Algorithm SHA256
```

After extracting the whole archive, run `.\verify_source.ps1` in the extracted folder to verify the package files.

### Requirements

- Motherboard: ZX-X99 D3 V1.31 (SMBIOS: ManBa 24); CPU: Intel Xeon E5 v3
- GPU: NVIDIA CMP 40HX 8 GB (`10de:1f0b`; it has no display output, so another display adapter is required)
- Windows 10/11 x64, UEFI/GPT
- BIOS:
  - Above 4G Decoding = **Enabled**
  - Re-Size BAR Support = **Enabled**
  - MMIO High Base = **1T**
  - MMIO High Size = **256G**
  - CSM = Disabled; Secure Boot = Disabled (the EFI is unsigned); Fast Boot should be disabled while testing

Tested only on this motherboard with the BIOS settings above.

### Installation

1. Extract the whole zip. Make sure `40HXInstaller.exe`, `40HXCheck.exe`, `fix-40hx-boot-entry.ps1` and `files\40HXUNLK.EFI` are present.
2. Run `40HXInstaller.exe` as Administrator:
   - choose Compute EFI when upgrading;
   - select **Experimental ReBAR relocation (8 GB BAR1)**; alternatively run `40HXInstaller.exe -rebar` as Administrator later.
3. The installer writes `S:\EFI\40HX\REBAR.CFG`, which should read `CMP40HX_REBAR_V1=1`.
4. **Before rebooting**, run this in an Administrator PowerShell in the extracted folder:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   It removes the installer's invalid BCD clone, creates a real UEFI `40HX Unlock` firmware boot entry and places it first in `BootOrder`. It does not reboot.
5. **Shut down and power on again** (cold boot) so `40HX Unlock` runs before Windows.
6. After signing in, wait about 15 seconds for the Gen3 logon task, then run `40HXCheck.exe` as Administrator. Expected results:
   - `Resizable BAR = Enabled`, `BAR1 = 8192 MB`; `40HXCheck` reports `ReBAR ✓ 已启用 (BAR1 8 GB)`
   - full compute unlock and PCIe Gen3 x16 (platform and driver dependent)
   - the EFI log contains `CMPUNLOCKER-REBAR: RESULT Active BAR1=0000010000000000 BAR3=0000010200000000 ...`
7. GPU-Z should also show Resizable BAR Enabled and BAR1 8192 MB.

### Troubleshooting

- **`40HX Unlock` is missing from the BIOS boot menu**: the upstream installer wrote a BCD clone, not a real UEFI entry. Run `fix-40hx-boot-entry.ps1` as above.
- **ReBAR is still 64 MB**: check the four BIOS settings, `REBAR.CFG=1`, that the ESP has the patched EFI (`872D…4519`), and that you cold-booted through `40HX Unlock`.
- **Script cannot find `S:\EFI\40HX\40HXUNLK.EFI`**: install this fork's EFI first, or mount the EFI System Partition as `S:` and retry. The script needs Administrator privileges.
- **It stops working after every cold boot**: the unlock is volatile and is reapplied by `40HX Unlock` on each cold boot/power cycle. Reset the BIOS options after a CMOS clear.

### More documentation

- [`windows/README.md`](windows/README.md): upstream Windows guide (Secure Boot, recovery, logs, etc.)
- [`ZX-X99-D3-V1.31.md`](ZX-X99-D3-V1.31.md): board-specific notes
- [`windows/FORK_CHANGES.md`](windows/FORK_CHANGES.md): detailed change log
- [`docs/licensing.md`](docs/licensing.md): licensing and third-party notices

This README covers Windows only.

### Licence and risk

The repository is under the MIT licence ([`LICENSE`](LICENSE)) and keeps upstream third-party licences and notices. This fork is not affiliated with NVIDIA or the upstream author. The ReBAR placement change is experimental and was validated only on this board with the BIOS settings above. Use at your own risk; no VBIOS flashing is involved.
