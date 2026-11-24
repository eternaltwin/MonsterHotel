param(
    [string]$ProcessName = "hl",
    [string]$OutFile = "scratch/window_cap.png"
)

Add-Type -AssemblyName System.Drawing

$code = @'
using System;
using System.Drawing;
using System.Text;
using System.Runtime.InteropServices;

public class WinCapture {
    [DllImport("user32.dll")]
    public static extern bool PrintWindow(IntPtr hWnd, IntPtr hdcBlt, uint nFlags);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll")]
    public static extern int GetClassName(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    public static Bitmap Capture(IntPtr hwnd) {
        RECT r;
        GetWindowRect(hwnd, out r);
        int w = r.Right - r.Left;
        int h = r.Bottom - r.Top;
        if (w <= 0 || h <= 0) return null;
        Bitmap bmp = new Bitmap(w, h);
        using (Graphics g = Graphics.FromImage(bmp)) {
            IntPtr hdc = g.GetHdc();
            bool ok = PrintWindow(hwnd, hdc, 2);
            if (!ok) {
                PrintWindow(hwnd, hdc, 0);
            }
            g.ReleaseHdc(hdc);
        }
        return bmp;
    }
}
'@

if (-not ([System.Management.Automation.PSTypeName]'WinCapture').Type) {
    Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing.dll
}

$procs = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue
if (-not $procs) {
    Write-Host "No process $ProcessName"
    exit 1
}

$sig2 = @'
[DllImport("user32.dll")]
public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
[DllImport("user32.dll")]
public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
[DllImport("user32.dll")]
public static extern bool IsWindowVisible(IntPtr hWnd);
public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
'@
if (-not ([System.Management.Automation.PSTypeName]'Win32.EnumHelper').Type) {
    Add-Type -MemberDefinition $sig2 -Name "EnumHelper" -Namespace "Win32"
}

$targetPid = $procs[0].Id
$bestHwnd = [IntPtr]::Zero
$bestArea = 0

$sbText = New-Object System.Text.StringBuilder 256
$sbClass = New-Object System.Text.StringBuilder 256

$cb = [Win32.EnumHelper+EnumWindowsProc]{
    param($hwnd, $lparam)
    $wPid = [uint32]0
    [Win32.EnumHelper]::GetWindowThreadProcessId($hwnd, [ref]$wPid)
    if ($wPid -eq $targetPid -and [Win32.EnumHelper]::IsWindowVisible($hwnd)) {
        $sbText.Clear() | Out-Null
        $sbClass.Clear() | Out-Null
        [WinCapture]::GetWindowText($hwnd, $sbText, 256) | Out-Null
        [WinCapture]::GetClassName($hwnd, $sbClass, 256) | Out-Null
        $r = New-Object WinCapture+RECT
        [WinCapture]::GetWindowRect($hwnd, [ref]$r)
        $w = $r.Right - $r.Left
        $h = $r.Bottom - $r.Top
        $area = $w * $h
        Write-Host "Window HWND ${hwnd}: title='$($sbText.ToString())' class='$($sbClass.ToString())' size=${w}x${h}"
        if ($area -gt $script:bestArea) {
            $script:bestArea = $area
            $script:bestHwnd = $hwnd
        }
    }
    return $true
}

[Win32.EnumHelper]::EnumWindows($cb, [IntPtr]::Zero)

if ($bestHwnd -eq [IntPtr]::Zero) {
    Write-Host "No visible window for PID $targetPid"
    exit 1
}

Write-Host "Capturing Best HWND $bestHwnd..."
$bmp = [WinCapture]::Capture($bestHwnd)
if ($bmp -ne $null) {
    $bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Window captured to $OutFile"
}
