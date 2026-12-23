# ZX-X99 D3 V1.31 + CMP 40HX 的 Windows ReBAR

[简体中文](#简体中文) | [English](#english)

> [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0 的非官方 Windows 分支。  
> 这是 [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0 的非官方 Windows 分支，改了两处：ReBAR 地址搜索从 4 GiB 改到 1 TiB，另加一个重建 UEFI 启动项的脚本。面向 ZX-X99 D3 V1.31 主板上的 CMP 40HX 8 GB。
> Unofficial Windows fork of [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0 for the CMP 40HX 8 GB on a ZX-X99 D3 V1.31 board: ReBAR search now starts at 1 TiB instead of 4 GiB, plus a boot-entry repair script.
> 源仓库 / Source: <https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31>

---

## 简体中文

### 这个补丁修的是什么

ZX-X99 D3 V1.31 的 BIOS 把 64 位 MMIO 高位窗口放在 **1 TB**（`MMIO High Base = 1T`，`MMIO High Size = 256G`）。原作者的解锁工具里，EFI 的寻址起点设得太低（4 GiB）；在这块板子上，它算出的 ReBAR 位置会是 72 GB 附近。这个位置不在主板的 MMIO 窗口里，显存读回全是 `FFFFFFFF`，EFI 报 `ApertureRejected`，BAR1 退回 64 MB。

本分支把寻址起点（锚点）从 `0x100000000`（4 GiB）改为 `0x10000000000`（1 TiB），让 BAR1 选中 1 TB 窗口内的位置。其余解锁逻辑未改。这与 CPU 型号无关；取决于主板和 BIOS 的 MMIO 窗口设置。

### BIOS 里这样设

- Above 4G Decoding = **Enabled**
- Re-Size BAR Support = **Enabled**
- MMIO High Base = **1T**
- MMIO High Size = **256G**
- CSM 关闭，Secure Boot 关闭（EFI 未签名）；测试时最好也关掉 Fast Boot

系统用 Windows 10/11 x64、UEFI/GPT。CMP 40HX 没有显示输出，还需要另一张显示卡。

仅在本主板和上述 BIOS 设置下验证过。

### 包里有什么

- `40HXInstaller.exe` ， 安装组件、EFI 和 ReBAR/Gen3 策略
- `40HXUninstaller.exe` ， 卸载组件并还原启动项
- `40HXCheck.exe` ， 查看算力、PCIe 和 ReBAR 状态
- `files/40HXUNLK.EFI` ， 1T 锚点的补丁版 EFI（SHA-256 `872D75A6…134519`）
- `fix-40hx-boot-entry.ps1` ， 修复安装器留下的无效启动项
- `ZX-X99-D3-V1.31.md` ， 这块主板的适配记录
- `verify_source.ps1`、`SHA256SUMS.txt` ， 校验包内文件
- `EFI应急修复指南.md`、`make_usb_efi.bat`、`copy_efi_verified.ps1` ， EFI 应急/USB 工具
- `FORK_CHANGES.md` ， 改动记录

### 怎么装

1. 先校验 zip：`Get-FileHash .\CMP40HX-Windows-v3.1.0-ZX-X99-D3-V1.31-FIX-1.zip -Algorithm SHA256`，和 GitHub 发布页的 `SHA256SUMS.txt` 对比。
2. 完整解压。在解压目录里可以运行 `.\verify_source.ps1` 校验包内文件。
3. 以管理员运行 `40HXInstaller.exe`，选择 Compute EFI（升级时），勾选 **Experimental ReBAR relocation (8 GB BAR1)**；也可以之后以管理员运行 `40HXInstaller.exe -rebar`。
4. 重启**之前**，在解压目录用管理员 PowerShell 运行：

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   它会删掉安装器生成的无效 BCD 克隆项，创建真正的 UEFI 启动项 `40HX Unlock`，并放到 `BootOrder` 第一位。不会重启电脑。
5. **关机再开机**（冷启动），让 `40HX Unlock` 在 Windows 之前执行解锁。
6. 登录后等约 15 秒，再以管理员运行 `40HXCheck.exe`。应该能看到 `ReBAR ✓ 已启用 (BAR1 8 GB)`、算力满血、PCIe Gen3 x16；GPU-Z 里应是 Resizable BAR Enabled、BAR1 8192 MB。

### 遇到问题

- **BIOS 里看不到 40HX Unlock**：运行 `fix-40hx-boot-entry.ps1`。安装器写的是 BCD 克隆项，不是真正的 UEFI 启动项。
- **ReBAR 还是 64 MB**：检查那四项 BIOS 设置、`S:\EFI\40HX\REBAR.CFG` 是否为 `CMP40HX_REBAR_V1=1`、ESP 上的 EFI 是否为本分支版本，并且确实是冷启动经过 `40HX Unlock`。
- **每次重启后失效**：解锁是易失性的，每次冷启动或断电后都要由 `40HX Unlock` 重新执行。
- **脚本找不到 `S:\EFI\40HX\40HXUNLK.EFI`**：先装好本分支 EFI，或把 EFI 系统分区挂到 `S:` 再试；脚本要管理员权限。

### 风险与许可

只适用于上述主板和 BIOS 设置，实验性改动，风险自负。不刷 VBIOS，解锁会随冷启动/断电消失。请保留一个可启动的 Windows 恢复介质。

仓库沿用 MIT 许可证和原项目的第三方声明，与 NVIDIA 及原作者无关。

完整说明、源码和问题反馈：<https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31>

---

## English

### What this patch fixes

On the ZX-X99 D3 V1.31 the BIOS puts the 64-bit MMIO high window at **1 TB** (`MMIO High Base = 1T`, `MMIO High Size = 256G`). The original author's unlock tool sets the EFI search start too low (4 GiB). On this board it picks a ReBAR position around 72 GB. That address is outside the board's MMIO window: VRAM reads back as `FFFFFFFF`, the EFI reports `ApertureRejected`, and BAR1 falls back to 64 MB.

The search start (anchor) is raised from `0x100000000` (4 GiB) to `0x10000000000` (1 TiB), so BAR1 lands inside the 1 TB window. Compute, Gen3 and RT logic are untouched. This is independent of the CPU model; it depends on the motherboard and the MMIO window configured by the BIOS.

### BIOS settings

- Above 4G Decoding = **Enabled**
- Re-Size BAR Support = **Enabled**
- MMIO High Base = **1T**
- MMIO High Size = **256G**
- CSM off, Secure Boot off (the EFI is unsigned); Fast Boot off while testing

Windows 10/11 x64 on UEFI/GPT. The CMP 40HX has no display outputs, so another display adapter is needed.

Validated only on this motherboard with the BIOS settings above.

### What is in the package

- `40HXInstaller.exe`: installs the components, EFI and ReBAR/Gen3 policy
- `40HXUninstaller.exe`: removes the components and restores the boot entry
- `40HXCheck.exe`: reports compute, PCIe and ReBAR state
- `files/40HXUNLK.EFI`: EFI with the 1 TiB anchor (SHA-256 `872D75A6…134519`)
- `fix-40hx-boot-entry.ps1`: repairs the invalid boot entry left by the installer
- `ZX-X99-D3-V1.31.md`: board-specific notes
- `verify_source.ps1`, `SHA256SUMS.txt`: package verification
- `EFI应急修复指南.md`, `make_usb_efi.bat`, `copy_efi_verified.ps1`: EFI recovery/USB tools
- `FORK_CHANGES.md`: change log

### How to install

1. Verify the zip first: `Get-FileHash .\CMP40HX-Windows-v3.1.0-ZX-X99-D3-V1.31-FIX-1.zip -Algorithm SHA256`, and compare it with `SHA256SUMS.txt` on the GitHub release page.
2. Extract the whole zip. In the extracted folder you can run `.\verify_source.ps1` to verify the package files.
3. Run `40HXInstaller.exe` as Administrator, choose Compute EFI when upgrading, and select **Experimental ReBAR relocation (8 GB BAR1)**; alternatively run `40HXInstaller.exe -rebar` as Administrator later.
4. **Before rebooting**, run in an Administrator PowerShell from the extracted folder:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   It removes the installer's invalid BCD clone, creates a real UEFI `40HX Unlock` entry and puts it first in `BootOrder`. It does not reboot.
5. **Shut down and power on again** (cold boot) so `40HX Unlock` runs before Windows.
6. After signing in wait about 15 seconds, then run `40HXCheck.exe` as Administrator. You should see `ReBAR ✓ 已启用 (BAR1 8 GB)`, full compute unlock and PCIe Gen3 x16; GPU-Z should show Resizable BAR Enabled and BAR1 8192 MB.

### Troubleshooting

- **`40HX Unlock` is missing from BIOS**: run `fix-40hx-boot-entry.ps1`. The installer wrote a BCD clone, not a real UEFI entry.
- **ReBAR is still 64 MB**: check the four BIOS options, `S:\EFI\40HX\REBAR.CFG` (`CMP40HX_REBAR_V1=1`), that the ESP has this fork's EFI, and that the cold boot went through `40HX Unlock`.
- **It stops working after every boot**: the unlock is volatile and must be reapplied by `40HX Unlock` on each cold boot/power cycle.
- **Script cannot find `S:\EFI\40HX\40HXUNLK.EFI`**: install this fork's EFI first, or mount the EFI System Partition as `S:` and retry. The script needs Administrator privileges.

### Risk and licence

Only for the board and BIOS settings above. Experimental, use at your own risk. No VBIOS flashing; the unlock disappears on a cold boot or power loss. Keep a bootable Windows recovery medium.

The repository keeps the MIT licence and third-party notices from the original project. It is not affiliated with NVIDIA or the original author.

Source and issue tracker: <https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31>
