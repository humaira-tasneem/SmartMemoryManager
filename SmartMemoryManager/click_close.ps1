Add-Type -TypeDefinition @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class WinCloseHelper {
    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc enumProc, IntPtr lParam);
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);
    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern bool EnumChildWindows(IntPtr hWndParent, EnumWindowsProc lpEnumFunc, IntPtr lParam);
    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);
    public const uint BM_CLICK = 0x00F5;
}
"@

$sb = New-Object System.Text.StringBuilder 1024
[WinCloseHelper]::EnumWindows({
    param($hwnd, $lparam)
    $len = [WinCloseHelper]::GetWindowText($hwnd, $sb, 1024)
    if ($sb.ToString() -eq "assembler status") {
        [WinCloseHelper]::EnumChildWindows($hwnd, {
            param($chwnd, $clparam)
            $len2 = [WinCloseHelper]::GetWindowText($chwnd, $sb, 1024)
            if ($sb.ToString() -eq "close") {
                [WinCloseHelper]::SendMessage($chwnd, [WinCloseHelper]::BM_CLICK, [IntPtr]::Zero, [IntPtr]::Zero)
            }
            return $true
        }, [IntPtr]::Zero)
    }
    return $true
}, [IntPtr]::Zero)
