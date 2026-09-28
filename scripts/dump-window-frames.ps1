# ============================================================
# dump-window-frames.ps1 —— 抓某个进程的顶层窗口"自身渲染结果"
# ------------------------------------------------------------
# 为什么需要它：**Windows 截屏 API 抓不到分层窗口**（`WA_TranslucentBackground` 的无边框浮层
# 就是 WS_EX_LAYERED）。用 `BitBlt`/`Graphics.CopyFromScreen` 截屏时这类窗口是空的 ——
# 于是"提示/弹层到底画没画出来"没法靠截屏判断。本脚本换 **Win32 `PrintWindow`**：
# 它让目标窗口自己渲染到我们给的 DC，因此能看到真实内容（也曾靠它定位到
# "Toast 卡片底板全透明"这个坑：窗口在、位置对，但只剩图标文字浮在空中）。
#
# 用法：
#   pwsh -File scripts/dump-window-frames.ps1 -ProcessId 1234
#   # 或按进程名自动找：
#   pwsh -File scripts/dump-window-frames.ps1 -ProcessName main
#
# 输出：
#   - 控制台列出该进程的全部顶层窗口（hwnd / visible / rect / 窗口类 / exstyle / 标题）
#   - 对"面积最小且像卡片"的那个窗口做 PrintWindow 抓图，落到 ./probe_win_<hwnd>.png
#   - 打印中心像素与"非空像素"统计（透明背景=中心 ARGB 为 0x00000000）
# ============================================================
param(
    [int]$ProcessId = 0,
    [string]$ProcessName = "",
    [string]$OutDir = ".",
    # 指定要抓的窗口句柄（省略时自动挑"最像卡片的小窗口"）
    [long]$Hwnd = 0,
    # 抓该进程**所有**可见且非零尺寸的窗口（排查多窗口时用）
    [switch]$All,
    # 改用**桌面截屏**（BitBlt 屏幕 DC）抓目标窗口所在区域，而不是 PrintWindow：
    # 更接近"用户眼睛看到什么"，且对普通窗口/子控件都有效
    [switch]$Desktop
)

Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
public class W32 {
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtr")] public static extern IntPtr GetWindowLongPtr(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [StructLayout(LayoutKind.Sequential)] public struct RECT { public int Left, Top, Right, Bottom; }
}
'@

if ($ProcessId -eq 0 -and $ProcessName -ne "") {
    $p = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $p) { Write-Output "找不到进程: $ProcessName"; exit 1 }
    $ProcessId = $p.Id
}
if ($ProcessId -eq 0) { Write-Output "需要 -ProcessId 或 -ProcessName"; exit 1 }

$found = New-Object System.Collections.ArrayList
$cb = [W32+EnumProc]{
    param($h, $l)
    $pid2 = 0
    [void][W32]::GetWindowThreadProcessId($h, [ref]$pid2)
    if ($pid2 -eq $ProcessId) {
        $r = New-Object W32+RECT
        [void][W32]::GetWindowRect($h, [ref]$r)
        $cls = New-Object System.Text.StringBuilder 256
        [void][W32]::GetClassName($h, $cls, 256)
        $txt = New-Object System.Text.StringBuilder 256
        [void][W32]::GetWindowText($h, $txt, 256)
        $ex = [int64][W32]::GetWindowLongPtr($h, -20)   # GWL_EXSTYLE
        [void]$found.Add([pscustomobject]@{
            hwnd = $h; vis = [W32]::IsWindowVisible($h)
            rect = "$($r.Left),$($r.Top) $($r.Right - $r.Left)x$($r.Bottom - $r.Top)"
            cls = $cls.ToString(); title = $txt.ToString(); exstyle = ("0x{0:X}" -f $ex)
            w = $r.Right - $r.Left; hh = $r.Bottom - $r.Top
            left = $r.Left; top = $r.Top   # 屏幕坐标（供 -Desktop 桌面截屏用）
        })
    }
    return $true
}
[void][W32]::EnumWindows($cb, [IntPtr]::Zero)

Write-Output "=== PID $ProcessId 的顶层窗口（Win32 视角）==="
foreach ($w in $found) {
    Write-Output ("hwnd={0} visible={1} rect={2} cls={3} exstyle={4} title='{5}'" -f $w.hwnd, $w.vis, $w.rect, $w.cls, $w.exstyle, $w.title)
}

$targets = @()
if ($Hwnd -ne 0) {
    $targets = @($found | Where-Object { $_.hwnd -eq [IntPtr]$Hwnd })
    if (-not $targets) { Write-Output "该进程下找不到 hwnd=$Hwnd"; exit 1 }
} elseif ($All) {
    $targets = @($found | Where-Object { $_.vis -and $_.w -gt 0 -and $_.hh -gt 0 })
} else {
    $targets = @($found | Where-Object { $_.w -gt 30 -and $_.w -lt 900 -and $_.hh -gt 20 -and $_.hh -lt 300 } |
            Sort-Object { $_.w * $_.hh } | Select-Object -First 1)
}
if (-not $targets) { Write-Output "未找到面积匹配的小窗口（浮层）"; exit 0 }

foreach ($t in $targets) {
    $mode = if ($Desktop) { "桌面截屏" } else { "PrintWindow" }
    Write-Output ("--- {2} 抓图: hwnd={0} {1} cls={3} ---" -f $t.hwnd, $t.rect, $mode, $t.cls)
    $bmp = New-Object System.Drawing.Bitmap $t.w, $t.hh
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    if ($Desktop) {
        # 从屏幕 DC 直接拷贝该窗口所在区域（窗口被遮挡时也会把遮挡物一起抓进来）
        $ok = $true
        $g.CopyFromScreen($t.left, $t.top, 0, 0, (New-Object System.Drawing.Size $t.w, $t.hh))
    } else {
        $hdc = $g.GetHdc()
        $ok = [W32]::PrintWindow($t.hwnd, $hdc, 2)   # PW_RENDERFULLCONTENT
        $g.ReleaseHdc($hdc)
    }
    $g.Dispose()
    $out = Join-Path $OutDir ("probe_win_{0}.png" -f $t.hwnd)
    $bmp.Save($out, [System.Drawing.Imaging.ImageFormat]::Png)

    $cx = [int]($t.w / 2); $cy = [int]($t.hh / 2)
    $nonEmpty = 0
    for ($y = 0; $y -lt $t.hh; $y += 2) {
        for ($x = 0; $x -lt $t.w; $x += 2) {
            $p = $bmp.GetPixel($x, $y)
            if ($p.A -gt 0 -and -not ($p.R -eq 0 -and $p.G -eq 0 -and $p.B -eq 0)) { $nonEmpty++ }
        }
    }
    $total = [int]($t.w / 2) * [int]($t.hh / 2)
    Write-Output ("PrintWindow ok={0} 中心像素={1}（全透明=0,0,0,0 说明底板没画）非空像素={2}/{3} 图片={4}" -f `
            $ok, $bmp.GetPixel($cx, $cy), $nonEmpty, $total, $out)
    $bmp.Dispose()
}
