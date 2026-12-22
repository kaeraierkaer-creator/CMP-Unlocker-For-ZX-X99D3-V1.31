# CMP 40HX Windows ReBAR — ZX-X99 D3 V1.31 Edition

[简体中文](#简体中文) | [English](#english)

> [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0 的非官方 Windows 派生版本。  
> Unofficial Windows-focused fork of [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0.
> 源仓库 / Source: <https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31>

---

## 简体中文

### 适用硬件

- 主板：ZX-X99 D3 V1.31（SMBIOS: ManBa 24）
- CPU：Intel Xeon E5 v3
- 显卡：NVIDIA CMP 40HX 8 GB（`10de:1f0b`，无显示输出）
- 系统：Windows 10/11 x64，UEFI/GPT

### BIOS 设置

- Above 4G Decoding = **Enabled**
- Re-Size BAR Support = **Enabled**
- MMIO High Base = **1T**
- MMIO High Size = **256G**
- CSM = Disabled；Secure Boot = Disabled（EFI 未签名）；测试时建议关闭 Fast Boot

### 包里有什么

- `40HXInstaller.exe`：安装组件、EFI 和 ReBAR/Gen3 策略
- `40HXUninstaller.exe`：卸载组件并还原启动项
- `40HXCheck.exe`：检查算力、PCIe 和 ReBAR 状态
- `files/40HXUNLK.EFI`：1T ReBAR 锚点补丁版 EFI（SHA-256 `872D75A6…134519`）
- `fix-40hx-boot-entry.ps1`：修复本主板安装器生成的无效启动项
- `ZX-X99-D3-V1.31.md`：主板适配记录
- `verify_source.ps1`、`SHA256SUMS.txt`：校验包内文件
- `EFI应急修复指南.md`、`make_usb_efi.bat`、`copy_efi_verified.ps1`：EFI 应急/回退工具
- `FORK_CHANGES.md`：改动记录

### 快速开始

1. 先校验 zip：在 PowerShell 里用 `Get-FileHash .\CMP40HX-Windows-v3.1.0-zx-x99.zip -Algorithm SHA256`，与 GitHub 发布页附件 `SHA256SUMS.txt` 对比。
2. 完整解压 zip。进入解压目录后，可在 PowerShell 运行 `.\verify_source.ps1` 校验包内文件。
3. 以管理员运行 `40HXInstaller.exe`：
   - 选择 Compute EFI（升级时）；
   - 勾选 **Experimental ReBAR relocation (8 GB BAR1)**，或稍后管理员运行 `40HXInstaller.exe -rebar`。
4. 重启前，在解压目录用管理员 PowerShell 运行：

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   这会删掉安装器留下的无效 BCD 克隆项，创建真正的 UEFI 启动项 `40HX Unlock`，并把 `BootOrder` 中的新启动项放到第一位。脚本不会重启。
5. 关机再开机（冷启动），让 `40HX Unlock` 在 Windows 之前运行。
6. 登录后等约 15 秒，再以管理员运行 `40HXCheck.exe`。预期看到 ReBAR ✓（BAR1 8 GB）、算力满血、PCIe Gen3 x16（平台/驱动相关）。
7. 也可以用 GPU-Z 确认 `Resizable BAR = Enabled`、`BAR1 = 8192 MB`。

### 为什么需要这个版本

上游 EFI 在本主板会把 8 GB BAR1 放到 72 GB 附近；本板的 64 位 MMIO 高位窗口从 1 TB 开始，因此上游会报 `ApertureRejected` 并回退到 64 MB。本分支把选址锚点从 `0x100000000` 改成 `0x10000000000`，所以 BAR1 能落在 1 TB 窗口。

### 常见问题

- **BIOS 里看不到 `40HX Unlock`**：运行 `fix-40hx-boot-entry.ps1`。上游安装器写的是 BCD 克隆项，不是真正的 UEFI 启动项。
- **ReBAR 还是 64 MB**：检查 BIOS 四项设置、`S:\EFI\40HX\REBAR.CFG` 是否为 `CMP40HX_REBAR_V1=1`、ESP 上的 EFI 是否为补丁版（`872D…4519`），并且确实冷启动经过了 `40HX Unlock`。
- **重启后解锁失效**：解锁是易失性的；每次冷启动/断电后都要由 `40HX Unlock` 重新执行。
- **脚本找不到 `S:\EFI\40HX\40HXUNLK.EFI`**：先装好本分支的 EFI，或把 EFI 系统分区挂到 `S:` 后重试；脚本需要管理员权限。

### 风险与许可

- 仅适用于以上主板 + BIOS 设置 + CMP 40HX；不要在其它主板套用。
- 不刷 VBIOS；解锁是易失的。保留一个可启动的 Windows 恢复介质。
- 本仓库沿用 MIT 许可证与上游第三方声明；与 NVIDIA 及上游作者无隶属关系。

详细说明、源码和问题反馈：<https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31>

---

## English

### Target hardware

- Motherboard: ZX-X99 D3 V1.31 (SMBIOS: ManBa 24)
- CPU: Intel Xeon E5 v3
- GPU: NVIDIA CMP 40HX 8 GB (`10de:1f0b`, no display outputs)
- OS: Windows 10/11 x64, UEFI/GPT

### BIOS settings

- Above 4G Decoding = **Enabled**
- Re-Size BAR Support = **Enabled**
- MMIO High Base = **1T**
- MMIO High Size = **256G**
- CSM = Disabled; Secure Boot = Disabled (the EFI is unsigned); Fast Boot should be off while testing

### What is in the package

- `40HXInstaller.exe`: installs the components, EFI and ReBAR/Gen3 policy
- `40HXUninstaller.exe`: removes the components and restores the boot entry
- `40HXCheck.exe`: reports compute, PCIe and ReBAR state
- `files/40HXUNLK.EFI`: patched EFI with the 1 TiB ReBAR anchor (SHA-256 `872D75A6…134519`)
- `fix-40hx-boot-entry.ps1`: repairs the invalid boot entry written by the installer on this board
- `ZX-X99-D3-V1.31.md`: board-specific notes
- `verify_source.ps1`, `SHA256SUMS.txt`: package verification
- `EFI应急修复指南.md`, `make_usb_efi.bat`, `copy_efi_verified.ps1`: EFI recovery/USB tools
- `FORK_CHANGES.md`: change log

### Quick start

1. Verify the zip first: in PowerShell run `Get-FileHash .\CMP40HX-Windows-v3.1.0-zx-x99.zip -Algorithm SHA256` and compare it with the `SHA256SUMS.txt` release asset.
2. Extract the whole zip. From the extracted folder you can run `.\verify_source.ps1` to verify the package files.
3. Run `40HXInstaller.exe` as Administrator:
   - choose Compute EFI when upgrading;
   - select **Experimental ReBAR relocation (8 GB BAR1)**, or run `40HXInstaller.exe -rebar` as Administrator later.
4. Before rebooting, run this in an Administrator PowerShell from the extracted folder:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   It removes the unused BCD clone left by the installer, creates a real UEFI `40HX Unlock` boot entry and puts it first in `BootOrder`. It does not reboot.
5. Shut down and power on again (cold boot) so `40HX Unlock` runs before Windows.
6. After signing in, wait about 15 seconds and run `40HXCheck.exe` as Administrator. Expected: ReBAR ✓ (BAR1 8 GB), full compute unlock, PCIe Gen3 x16 (platform/driver dependent).
7. GPU-Z should confirm `Resizable BAR = Enabled` and `BAR1 = 8192 MB`.

### Why this fork is needed

On this board the upstream EFI places the 8 GB BAR1 near 72 GB, while the board's 64-bit MMIO high window starts at 1 TB. Upstream therefore reports `ApertureRejected` and falls back to a 64 MB BAR1. This fork changes the placement anchor from `0x100000000` to `0x10000000000`, so BAR1 fits in the 1 TB window.

### Troubleshooting

- **`40HX Unlock` missing from BIOS**: run `fix-40hx-boot-entry.ps1`. The upstream installer wrote a BCD clone, not a real UEFI entry.
- **ReBAR still 64 MB**: check the four BIOS settings, that `S:\EFI\40HX\REBAR.CFG` reads `CMP40HX_REBAR_V1=1`, that the ESP has the patched EFI (`872D…4519`), and that the cold boot went through `40HX Unlock`.
- **Unlock lost after reboot**: the unlock is volatile and must be reapplied by `40HX Unlock` on every cold boot/power cycle.
- **Script cannot find `S:\EFI\40HX\40HXUNLK.EFI`**: install this fork's EFI first, or mount the EFI System Partition as `S:` and retry. The script needs Administrator privileges.

### Risk and licence

- Only for the motherboard, BIOS settings and GPU above; do not use it on other boards.
- No VBIOS flashing; the unlock is volatile. Keep a bootable Windows recovery medium.
- This repository keeps the MIT licence and upstream third-party notices; it is not affiliated with NVIDIA or the upstream author.

Full documentation, source and issue tracker: <https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31>
