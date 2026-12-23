# ZX-X99 D3 V1.31 + CMP 40HX 的 Windows ReBAR

[简体中文](#简体中文) | [English](#english)

> ZX-X99 D3 V1.31 的 BIOS 把 64 位 MMIO 窗口放在 1 TB。原版 EFI 在这块板上会把 ReBAR 地址选到 72 GB 附近，进不到这个窗口里，BAR1 只能退回 64 MB。这个分支把 ReBAR 的搜索起点从 4 GiB 改到 1 TiB，并补了重建 UEFI 启动项的脚本。基于 [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0。
> The BIOS of this ZX-X99 D3 V1.31 board puts its 64-bit MMIO window at 1 TB. Stock EFI picks a ReBAR address near 72 GB, outside that window, so BAR1 falls back to 64 MB. This fork starts the search at 1 TiB and adds a script that rebuilds the UEFI boot entry. Based on [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0.

---

## 简体中文

### 背景：ReBAR 窗口选址

这块主板的 BIOS 把 64 位 MMIO 高位窗口放在 **1 TB**（`MMIO High Base = 1T`，`MMIO High Size = 256G`）。原作者的解锁工具里，EFI 的寻址起点设得太低（4 GiB）；在这块板子上，它算出的 ReBAR 位置会是 72 GB 附近。这个位置不在主板的 MMIO 窗口里，显存读回全是 `FFFFFFFF`，EFI 报 `ApertureRejected`，BAR1 退回 64 MB。

改动只有一处：将寻址起点（锚点）从 `0x100000000`（4 GiB）提高到 `0x10000000000`（1 TiB），让 BAR1 选中 1 TB 窗口内的位置。其余解锁逻辑未改。

与 CPU 型号无关；关键在于主板和 BIOS 的 MMIO 窗口设置。

### 改了哪里

- `windows/efi-rust/core/src/rebar.rs`：ReBAR 搜索起点 4 GiB → 1 TiB
- `windows/tools/unlock40x/unlock40x_v70.c`：C 参考实现同步同一个锚点
- `windows/tools/inst40hx/efi_upgrade_test.go`：同步嵌入 EFI 的校验哈希
- `windows/tools/inst40hx/embed/40HXUNLK.EFI`：由修改后的源码经 CI 重建的 EFI
- `windows/tools/fix-40hx-boot-entry.ps1`：修复安装器在这块板上留下的无效启动项
- 根 README 和发布包里的说明：中英双语、只写 Windows

### 下载

在 [Releases](https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31/releases) 页面下载：

- `CMP40HX-Windows-v3.1.0-ZX-X99-D3-V1.31-FIX-1.zip`
- `SHA256SUMS.txt`

（GitHub 标签不能包含空格，所以文件名中的主板名写成 `ZX-X99-D3-V1.31`。）

在 PowerShell 里校验（对照 `SHA256SUMS.txt` 里那一行）：

```powershell
Get-FileHash .\CMP40HX-Windows-v3.1.0-ZX-X99-D3-V1.31-FIX-1.zip -Algorithm SHA256
```

解压后，在解压目录运行 `.\verify_source.ps1` 可以校验包内文件。

### 前提

- 主板是 ZX-X99 D3 V1.31，BIOS 里能设置这几项：
  - Above 4G Decoding = **Enabled**
  - Re-Size BAR Support = **Enabled**
  - MMIO High Base = **1T**
  - MMIO High Size = **256G**
  - CSM = Disabled；Secure Boot = Disabled（EFI 未签名）；测试时最好也关掉 Fast Boot
- Windows 10/11 x64，UEFI/GPT；另外还需要一张显示卡，因为 CMP 40HX 没有显示输出。

仅在本主板和上述 BIOS 设置下验证过，其他主板不保证可用。

### 安装步骤

1. 完整解压 zip，确认包里有 `40HXInstaller.exe`、`40HXCheck.exe`、`fix-40hx-boot-entry.ps1`、`files\40HXUNLK.EFI`。
2. 以管理员运行 `40HXInstaller.exe`：
   - 升级时选择 Compute EFI；
   - 勾选 **Experimental ReBAR relocation (8 GB BAR1)**；也可以之后再以管理员运行 `40HXInstaller.exe -rebar`。
3. 安装器会写入 `S:\EFI\40HX\REBAR.CFG`，内容应为 `CMP40HX_REBAR_V1=1`。
4. 重启**之前**，在解压目录用管理员 PowerShell 运行：

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   它会删掉安装器留下的无效 BCD 克隆项，创建真正的 UEFI 启动项 `40HX Unlock`，并把它排到 `BootOrder` 第一位。脚本不会重启电脑。
5. **关机再开机**（冷启动），让 `40HX Unlock` 在 Windows 之前执行解锁。
6. 进入 Windows 后等约 15 秒（Gen3 登录任务），再以管理员运行 `40HXCheck.exe`。预期看到：
   - `Resizable BAR = Enabled`、`BAR1 = 8192 MB`，`40HXCheck` 显示 `ReBAR ✓ 已启用 (BAR1 8 GB)`
   - 算力满血、PCIe Gen3 x16（看平台和驱动）
   - EFI 日志里有 `CMPUNLOCKER-REBAR: RESULT Active BAR1=0000010000000000 BAR3=0000010200000000 ...`
7. GPU-Z 也应当显示 Resizable BAR Enabled、BAR1 8192 MB。

### 常见问题

- **BIOS 启动菜单里看不到 40HX Unlock**：原作者的安装器写进去的是 BCD 克隆项，不是真正的 UEFI 启动项。运行上面的 `fix-40hx-boot-entry.ps1`。
- **ReBAR 还是 64 MB**：检查 BIOS 这四项、`REBAR.CFG=1`、ESP 上是不是本分支的 EFI，并且确实是冷启动经过 `40HX Unlock`。
- **脚本找不到 `S:\EFI\40HX\40HXUNLK.EFI`**：先装好本分支的解锁 EFI，或把 EFI 系统分区挂到 `S:` 再试；脚本需要管理员权限。
- **每次冷启动后失效**：解锁是易失性的，每次冷启动或断电后都要由 `40HX Unlock` 重新执行。清 CMOS 后要重新设置 BIOS。

### 更多文档

- [`windows/README.md`](windows/README.md)：原项目的 Windows 详细指南（Secure Boot、恢复、日志等）
- [`ZX-X99-D3-V1.31.md`](ZX-X99-D3-V1.31.md)：这块主板的适配记录
- [`windows/FORK_CHANGES.md`](windows/FORK_CHANGES.md)：具体改动记录
- [`docs/licensing.md`](docs/licensing.md)：许可证和第三方声明

### 许可证与风险

仓库沿用 MIT 许可证（[`LICENSE`](LICENSE)），也保留原项目的第三方许可证和声明。本分支与 NVIDIA 及原作者无关。

ReBAR 选址属于实验性改动，仅在本主板和上述 BIOS 设置下验证过。使用风险自负；不刷 VBIOS。

---

## English

This is an unofficial fork of [Cyridd/cmpunlocker](https://github.com/Cyridd/cmpunlocker) v3.1.0. The only goal is to make 8 GB ReBAR work on Windows with the **ZX-X99 D3 V1.31** motherboard and a CMP 40HX.

### Background: ReBAR placement

On the ZX-X99 D3 V1.31 the BIOS puts the 64-bit MMIO high window at **1 TB** (`MMIO High Base = 1T`, `MMIO High Size = 256G`). The original author's unlock tool sets the EFI search start too low (4 GiB). On this board it picks a ReBAR position around 72 GB. That address is outside the board's MMIO window: VRAM reads come back as `FFFFFFFF`, the EFI reports `ApertureRejected`, and BAR1 falls back to 64 MB.

The only change is raising the search start (anchor) from `0x100000000` (4 GiB) to `0x10000000000` (1 TiB), so BAR1 lands inside the 1 TB window. Compute, Gen3 and RT logic are untouched.

This is independent of the CPU model; it depends on the board and the MMIO window exposed by its BIOS.

### What changed

- `windows/efi-rust/core/src/rebar.rs`: ReBAR search anchor 4 GiB → 1 TiB
- `windows/tools/unlock40x/unlock40x_v70.c`: same anchor in the C reference implementation
- `windows/tools/inst40hx/efi_upgrade_test.go`: updated pinned hash for the embedded EFI
- `windows/tools/inst40hx/embed/40HXUNLK.EFI`: EFI rebuilt by CI from the modified source
- `windows/tools/fix-40hx-boot-entry.ps1`: repairs the broken boot entry this board's installer leaves behind
- Root README and release-package README: bilingual, Windows only

### Download

From the [Releases](https://github.com/kaeraierkaer-creator/CMP-Unlocker-For-ZX-X99D3-V1.31/releases) page:

- `CMP40HX-Windows-v3.1.0-ZX-X99-D3-V1.31-FIX-1.zip`
- `SHA256SUMS.txt`

(Git tags cannot contain spaces, so the board name appears as `ZX-X99-D3-V1.31` in the file name.)

Verify the archive against the value in `SHA256SUMS.txt`:

```powershell
Get-FileHash .\CMP40HX-Windows-v3.1.0-ZX-X99-D3-V1.31-FIX-1.zip -Algorithm SHA256
```

After extracting, run `.\verify_source.ps1` to check the files inside the package.

### Prerequisites

- ZX-X99 D3 V1.31, with these BIOS options:
  - Above 4G Decoding = **Enabled**
  - Re-Size BAR Support = **Enabled**
  - MMIO High Base = **1T**
  - MMIO High Size = **256G**
  - CSM = Disabled; Secure Boot = Disabled (the EFI is unsigned); Fast Boot should be off while testing
- Windows 10/11 x64, UEFI/GPT, plus another display adapter — the CMP 40HX has no display outputs.

Validated only on this motherboard with the BIOS settings above. Do not apply it to other boards.

### Installation

1. Extract the whole zip. Check that `40HXInstaller.exe`, `40HXCheck.exe`, `fix-40hx-boot-entry.ps1` and `files\40HXUNLK.EFI` are there.
2. Run `40HXInstaller.exe` as Administrator:
   - choose Compute EFI when upgrading;
   - select **Experimental ReBAR relocation (8 GB BAR1)**; alternatively run `40HXInstaller.exe -rebar` as Administrator later.
3. The installer writes `S:\EFI\40HX\REBAR.CFG`, which should read `CMP40HX_REBAR_V1=1`.
4. **Before rebooting**, run this in an Administrator PowerShell from the extracted folder:

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\fix-40hx-boot-entry.ps1
   ```

   It removes the installer's invalid BCD clone, creates a real UEFI `40HX Unlock` boot entry and puts it first in `BootOrder`. It does not reboot.
5. **Shut down and power on again** (cold boot), so `40HX Unlock` runs before Windows.
6. After signing in, wait about 15 seconds for the Gen3 logon task, then run `40HXCheck.exe` as Administrator. You should see:
   - `Resizable BAR = Enabled`, `BAR1 = 8192 MB`; `40HXCheck` reports `ReBAR ✓ 已启用 (BAR1 8 GB)`
   - full compute unlock and PCIe Gen3 x16 (platform and driver dependent)
   - an EFI log line like `CMPUNLOCKER-REBAR: RESULT Active BAR1=0000010000000000 BAR3=0000010200000000 ...`
7. GPU-Z should also show Resizable BAR Enabled and BAR1 8192 MB.

### Troubleshooting

- **`40HX Unlock` is missing from the BIOS boot menu**: the original installer wrote a BCD clone, not a real UEFI entry. Run `fix-40hx-boot-entry.ps1` as above.
- **ReBAR is still 64 MB**: check the four BIOS options, `REBAR.CFG=1`, that the ESP has this fork's EFI, and that you cold-booted through `40HX Unlock`.
- **Script cannot find `S:\EFI\40HX\40HXUNLK.EFI`**: install this fork's EFI first, or mount the EFI System Partition as `S:` and retry. The script needs Administrator privileges.
- **It stops working after every cold boot**: the unlock is volatile and is reapplied by `40HX Unlock` on each cold boot/power cycle. Reset the BIOS options after a CMOS clear.

### More documentation

- [`windows/README.md`](windows/README.md): original project Windows guide (Secure Boot, recovery, logs, etc.)
- [`ZX-X99-D3-V1.31.md`](ZX-X99-D3-V1.31.md): board-specific notes
- [`windows/FORK_CHANGES.md`](windows/FORK_CHANGES.md): detailed change log
- [`docs/licensing.md`](docs/licensing.md): licences and third-party notices

### Licence and risk

The repository uses the MIT licence ([`LICENSE`](LICENSE)) and keeps third-party licences and notices from the original project. This fork is not affiliated with NVIDIA or the original author.

The ReBAR placement change is experimental and was only validated on this board with the BIOS settings above. Use at your own risk; no VBIOS flashing is involved.
