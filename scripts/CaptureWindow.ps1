param(
    [string]$ProcessName = "hl",
    [string]$OutFile = "scratch/window_test.png"
)

Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

$proc = Get-Process -Name $ProcessName -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $proc) {
    Write-Host "Process $ProcessName not found."
    exit 1
}

$sig = @'
[DllImport("user32.dll")]
public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);
[DllImport("user32.dll")]
public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);
[DllImport("user32.dll")]
public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);
[DllImport("user32.dll")]
public static extern bool IsWindowVisible(IntPtr hWnd);
[DllImport("user32.dll")]
public static extern int GetWindowText(IntPtr hWnd, System.Text.StringBuilder lpString, int nMaxCount);

public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

public struct RECT {
    public int Left;
    public int Top;
    public int Right;
    public int Bottom;
}
'@

if (-not ([System.Management.Automation.PSTypeName]'Win32.WindowFinder').Type) {
    Add-Type -MemberDefinition $sig -Name "WindowFinder" -Namespace "Win32"
}

$targetPid = $proc.Id
$foundHwnd = [IntPtr]::Zero

$callback = [Win32.WindowFinder+EnumWindowsProc]{
    param($hwnd, $lparam)
    $wndPid = [uint32]0
    [Win32.WindowFinder]::GetWindowThreadProcessId($hwnd, [ref]$wndPid)
    if ($wndPid -eq $targetPid -and [Win32.WindowFinder]::IsWindowVisible($hwnd)) {
        $rect = New-Object Win32.WindowFinder+RECT
        [Win32.WindowFinder]::GetWindowRect($hwnd, [ref]$rect)
        $w = $rect.Right - $rect.Left
        $h = $rect.Bottom - $rect.Top
        if ($w -gt 50 -and $h -gt 50) {
            $script:foundHwnd = $hwnd
            return $false # Stop enumerating
        }
    }
    return $true
}

[Win32.WindowFinder]::EnumWindows($callback, [IntPtr]::Zero)

if ($foundHwnd -eq [IntPtr]::Zero) {
    Write-Host "Could not find visible window for PID $targetPid ($ProcessName)"
    exit 1
}

$rect = New-Object Win32.WindowFinder+RECT
[Win32.WindowFinder]::GetWindowRect($foundHwnd, [ref]$rect)
$w = $rect.Right - $rect.Left
$h = $rect.Bottom - $rect.Top

Write-Host "Found window HWND ${foundHwnd}: ${w}x${h} at ($($rect.Left), $($rect.Top))"

$bmp = New-Object System.Drawing.Bitmap($w, $h)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.CopyFromScreen($rect.Left, $rect.Top, 0, 0, (New-Object System.Drawing.Size($w, $h)))
$bmp.Save($OutFile, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose()
$bmp.Dispose()

Write-Host "Screenshot saved to $OutFile"
