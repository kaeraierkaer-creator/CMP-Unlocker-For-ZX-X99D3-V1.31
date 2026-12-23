# SPDX-License-Identifier: MIT
# ZX-X99 D3 V1.31: rebuild a real UEFI "40HX Unlock" boot entry.
# Run as Administrator. This script does not reboot.
# Optional: -NoPause for unattended runs.
param([switch]$NoPause)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.Encoding]::UTF8
$isAdmin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if(-not $isAdmin){
  Write-Host '需要管理员权限，正在请求提升...'
  try {
    $argline='-NoProfile -ExecutionPolicy Bypass -File "' + $PSCommandPath + '"'
    if($NoPause){ $argline += ' -NoPause' }
    $p=Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argline -PassThru -Wait
    exit $p.ExitCode
  } catch {
    Write-Host '没有拿到管理员权限，脚本退出。' -ForegroundColor Red
    if(-not $NoPause){ Read-Host '按回车退出' }
    exit 1
  }
}
$logDir=Join-Path $env:LOCALAPPDATA '40HXUnlock\logs'
try { New-Item -ItemType Directory -Force $logDir | Out-Null } catch {}
$logPath=Join-Path $logDir 'fix-boot-entry.log'
try { Start-Transcript -Path $logPath -Force | Out-Null } catch {}
trap {
  Write-Host ('出错: ' + $_.Exception.Message) -ForegroundColor Red
  try { Stop-Transcript | Out-Null } catch {}
  if(-not $NoPause){ Read-Host '按回车退出' }
  exit 1
}

# Locate the ESP and check that the unlock EFI exists.
if(-not (Test-Path 'S:\EFI\40HX\40HXUNLK.EFI')){
  & mountvol.exe 'S:' /S | Out-Null
  Start-Sleep -Milliseconds 500
}
if(-not (Test-Path 'S:\EFI\40HX\40HXUNLK.EFI')){
  throw '找不到 S:\EFI\40HX\40HXUNLK.EFI。请先安装解锁 EFI；如果 ESP 没有挂到 S:，请先挂载再重试。'
}
$hf=(Get-FileHash 'S:\EFI\40HX\40HXUNLK.EFI' -Algorithm SHA256).Hash
Write-Host ("解锁 EFI: sha256=" + $hf)
if($hf -eq '872D75A6F21BD3D02DE867318FFFD76EC8EB28C6386C496C5CCF7F758E134519'){
  Write-Host '检测到 ZX-X99 1T ReBAR 补丁版 EFI。'
} else {
  Write-Warning '这不是本分支的 1T 补丁版 EFI（应为 872D…4519）。可以继续修启动项，但 ReBAR 可能仍会回退到 64 MB。'
}

$rebarCfg='S:\EFI\40HX\REBAR.CFG'
if(Test-Path $rebarCfg){
  $rebarValue=(Get-Content $rebarCfg -Raw -ErrorAction SilentlyContinue)
  if($null -ne $rebarValue -and $rebarValue.Trim() -ne 'CMP40HX_REBAR_V1=1'){
    Write-Warning ('REBAR.CFG 当前是 ' + $rebarValue.Trim() + '，不是 CMP40HX_REBAR_V1=1。')
    Write-Host '启动项修好后 ReBAR 仍然不会开。请用管理员运行 40HXInstaller.exe -rebar，或把 REBAR.CFG 的内容改成 CMP40HX_REBAR_V1=1。' -ForegroundColor Yellow
  }
} else {
  Write-Warning 'ESP 上没有 REBAR.CFG，ReBAR 策略未开启；请先用管理员运行 40HXInstaller.exe -rebar。'
}

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class UefiZxBoot {
  [DllImport("advapi32.dll", SetLastError=true)] static extern bool OpenProcessToken(IntPtr h, uint access, out IntPtr tok);
  [DllImport("advapi32.dll", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool LookupPrivilegeValue(string sys, string name, out long luid);
  [DllImport("advapi32.dll", SetLastError=true)] static extern bool AdjustTokenPrivileges(IntPtr tok, bool disableAll, ref TOKEN_PRIVILEGES newState, uint len, IntPtr prev, IntPtr retLen);
  [DllImport("kernel32.dll")] static extern IntPtr GetCurrentProcess();
  [DllImport("kernel32.dll", SetLastError=true)] static extern bool CloseHandle(IntPtr h);
  [StructLayout(LayoutKind.Sequential, Pack=4)] struct TOKEN_PRIVILEGES { public uint Count; public long Luid; public uint Attr; }
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] static extern uint GetFirmwareEnvironmentVariableExW(string name, string guid, byte[] buffer, uint size, out uint attr);
  [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] static extern bool SetFirmwareEnvironmentVariableExW(string name, string guid, byte[] buffer, uint size, uint attr);
  static string G = "{8be4df61-93ca-11d2-aa0d-00e098032b8c}";
  public static void Enable() {
    IntPtr tok; if (!OpenProcessToken(GetCurrentProcess(), 0x28, out tok)) throw new Exception("OpenProcessToken " + Marshal.GetLastWin32Error());
    long luid; if (!LookupPrivilegeValue(null, "SeSystemEnvironmentPrivilege", out luid)) throw new Exception("LookupPrivilegeValue " + Marshal.GetLastWin32Error());
    TOKEN_PRIVILEGES tp = new TOKEN_PRIVILEGES(); tp.Count=1; tp.Luid=luid; tp.Attr=2;
    if (!AdjustTokenPrivileges(tok,false,ref tp,0,IntPtr.Zero,IntPtr.Zero)) throw new Exception("AdjustTokenPrivileges " + Marshal.GetLastWin32Error());
    int e=Marshal.GetLastWin32Error(); if(e!=0) throw new Exception("AdjustTokenPrivileges err " + e);
    CloseHandle(tok);
  }
  public static byte[] Read(string name) {
    byte[] buf = new byte[16384]; uint a=0;
    uint n = GetFirmwareEnvironmentVariableExW(name, G, buf, 16384, out a);
    if(n==0){ int err=Marshal.GetLastWin32Error(); if(err==234){ buf=new byte[a]; n=GetFirmwareEnvironmentVariableExW(name,G,buf,(uint)a,out a); } else throw new Exception("read " + name + " err=" + err); }
    byte[] r=new byte[n]; Array.Copy(buf,r,(int)n); return r;
  }
  public static void Write(string name, byte[] data, uint attr) {
    if(!SetFirmwareEnvironmentVariableExW(name,G,data,(uint)data.Length,attr)) throw new Exception("write " + name + " err=" + Marshal.GetLastWin32Error());
  }
}
"@
[UefiZxBoot]::Enable()

# The upstream installer creates a BCD-only "Windows Boot Manager" clone named
# "40HX Unlock". It is not a real UEFI Boot#### entry, so firmware setup cannot
# display it. Remove that clone before creating the real entry below.
$fw = (& bcdedit.exe /enum firmware 2>&1 | Out-String)
$removed = 0
foreach($block in ($fw -split "(`r?`n){2,}")){
  if(($block -match '(?m)^Windows Boot Manager\s*$') -and ($block -match '(?m)^description\s+40HX Unlock\s*$') -and ($block -match '(?m)^identifier\s+(\{[0-9a-fA-F-]+\})')){
    $guid = $Matches[1]
    Write-Host ("移除安装器的无效克隆项: " + $guid)
    & bcdedit.exe /set '{fwbootmgr}' displayorder $guid /remove 2>&1 | Out-Null
    & bcdedit.exe /delete $guid /f 2>&1 | Out-Null
    $removed++
  }
}
if($removed -eq 0){ Write-Host '没有发现无效克隆项（可能已经清理过）。' }
Start-Sleep -Milliseconds 300

function Get-Entry([int]$n){
  $name = 'Boot{0:X4}' -f $n
  try { $b = [UefiZxBoot]::Read($name) } catch { return $null }
  $j=6; $desc=@(); while($j+1 -lt $b.Length -and -not ($b[$j] -eq 0 -and $b[$j+1] -eq 0)){ $desc += [char]([BitConverter]::ToUInt16($b,$j)); $j+=2 }
  $u = [Text.Encoding]::Unicode.GetString($b)
  return [pscustomobject]@{ Number=$n; Bytes=$b; Desc=(-join $desc); HasBootMgr=$u.Contains('BOOTMGFW.EFI'); HasUnlock=$u.Contains('\EFI\40HX\40HXUNLK.EFI') }
}

$entries=@()
for($i=0; $i -lt 0x100; $i++){ $e=Get-Entry $i; if($e){ $entries += $e } }
$bo=[UefiZxBoot]::Read('BootOrder'); $order=@()
for($i=0; $i+1 -lt $bo.Length; $i+=2){ $order += [int][BitConverter]::ToUInt16($bo,$i) }
$nums=@($entries | ForEach-Object { $_.Number })
$order=@($order | Where-Object { $nums -contains $_ } | Select-Object -Unique)
Write-Host ('当前 BootOrder: ' + (($order | ForEach-Object { '{0:X4}' -f $_ }) -join ' '))

$existing=@($entries | Where-Object { $_.Desc -eq '40HX Unlock' -and $_.HasUnlock })
if($existing.Count -gt 0){
  $use=$existing[0].Number
  Write-Host ("已有有效的 40HX Unlock 启动项: Boot{0:X4}" -f $use)
} else {
  $wbm=$entries | Where-Object { $_.HasBootMgr } | Select-Object -First 1
  if(-not $wbm){ throw '找不到 Windows Boot Manager 的启动变量，无法获取 ESP 设备路径。' }
  $b=$wbm.Bytes
  $fpl=[BitConverter]::ToUInt16($b,4)
  $p=6
  while(-not ($b[$p] -eq 0 -and $b[$p+1] -eq 0)){ $p+=2 }
  $p+=2; $end=$p+$fpl; $hd=$null
  while($p -lt $end){
    $t=$b[$p]; $s=$b[$p+1]; $len=[BitConverter]::ToUInt16($b,$p+2)
    if($t -eq 4 -and $s -eq 1){ $hd=[byte[]]$b[$p..($p+$len-1)]; break }
    if($len -eq 0){ break }
    $p += $len
  }
  if(-not $hd){ throw '没找到 Windows Boot Manager 的硬盘设备路径节点。' }
  $free=$null
  for($i=0; $i -lt 0x100; $i++){ if(-not ($nums -contains $i)){ $free=$i; break } }
  if($null -eq $free){ throw '没有空闲的 Boot#### 槽位。' }
  $fp=[Text.Encoding]::Unicode.GetBytes('\EFI\40HX\40HXUNLK.EFI') + [byte[]]@(0,0)
  $nodeLen=4+$fp.Length
  $fpNode=New-Object 'byte[]' $nodeLen
  $fpNode[0]=0x04; $fpNode[1]=0x04; $fpNode[2]=[byte]($nodeLen -band 0xFF); $fpNode[3]=[byte](($nodeLen -shr 8) -band 0xFF)
  [Array]::Copy($fp,0,$fpNode,4,$fp.Length)
  $endNode=[byte[]]@(0x7F,0xFF,0x04,0x00)
  $desc=[Text.Encoding]::Unicode.GetBytes('40HX Unlock') + [byte[]]@(0,0)
  $list=New-Object 'System.Collections.Generic.List[byte]'
  $fpl2=$hd.Length+$fpNode.Length+$endNode.Length
  $list.AddRange([BitConverter]::GetBytes([uint32]1))
  $list.AddRange([BitConverter]::GetBytes([uint16]$fpl2))
  $list.AddRange([byte[]]$desc); $list.AddRange([byte[]]$hd); $list.AddRange([byte[]]$fpNode); $list.AddRange([byte[]]$endNode)
  $payload=$list.ToArray()
  $newName='Boot{0:X4}' -f $free
  [UefiZxBoot]::Write($newName,$payload,7)
  $use=$free
  Write-Host ("已创建 UEFI 固件启动项: {0} (40HX Unlock)" -f $newName)
}

$rest=@($order | Where-Object { $_ -ne $use } | Select-Object -Unique)
$final=@($use) + $rest
$boBytes=New-Object 'byte[]' ($final.Count*2)
for($i=0; $i -lt $final.Count; $i++){ [Array]::Copy([BitConverter]::GetBytes([uint16]$final[$i]),0,$boBytes,$i*2,2) }
[UefiZxBoot]::Write('BootOrder',$boBytes,7)
Start-Sleep -Milliseconds 400

$bo2=[UefiZxBoot]::Read('BootOrder'); $o2=@()
for($i=0; $i+1 -lt $bo2.Length; $i+=2){ $o2 += [int][BitConverter]::ToUInt16($bo2,$i) }
Write-Host ('最终 BootOrder: ' + (($o2 | ForEach-Object { '{0:X4}' -f $_ }) -join ' '))
foreach($num in $o2){
  $e=Get-Entry $num
  if($e){ Write-Host ("Boot{0:X4}: {1}" -f $num,$e.Desc) } else { Write-Host ("Boot{0:X4}: 缺失?" -f $num) -ForegroundColor Red }
}
Write-Host '完成。请冷重启，并在开机时确认执行 40HX Unlock。'
try { Stop-Transcript | Out-Null } catch {}
if(-not $NoPause){ Read-Host '按回车退出' }