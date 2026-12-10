# Give WezTerm's windows a dark (or light) Acrylic backdrop, whatever the Windows app mode is.
#
# Windows tints the Acrylic blur behind a window by the window's own dark-mode flag
# (DWMWA_USE_IMMERSIVE_DARK_MODE), which WezTerm leaves at the app mode
# (AppsUseLightTheme). With light apps the blur came out milky grey behind the 0.5 opacity
# (backdrop 121,121,129 against 57,57,65 dark, measured 2026-12-10). WezTerm has no option for
# it, so wezterm.lua runs this script in the background for each new window.
#
# Usage: dark-backdrop.ps1 -ProcessId <wezterm-gui pid> [-Light]
param(
    [Parameter(Mandatory = $true)] [int]$ProcessId,
    [switch]$Light
)

$ErrorActionPreference = 'Stop'

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class DotsBackdrop {
    delegate bool EnumProc(IntPtr hwnd, IntPtr lParam);
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc proc, IntPtr lParam);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);

    const int DWMWA_USE_IMMERSIVE_DARK_MODE = 20;

    // Sets the flag on every visible top-level window of the process; returns how many.
    public static int Apply(uint processId, bool dark) {
        var windows = new List<IntPtr>();
        EnumWindows(delegate (IntPtr hwnd, IntPtr lParam) {
            uint pid;
            GetWindowThreadProcessId(hwnd, out pid);
            if (pid == processId && IsWindowVisible(hwnd)) { windows.Add(hwnd); }
            return true;
        }, IntPtr.Zero);
        int value = dark ? 1 : 0;
        foreach (var hwnd in windows) {
            DwmSetWindowAttribute(hwnd, DWMWA_USE_IMMERSIVE_DARK_MODE, ref value, 4);
        }
        return windows.Count;
    }
}
'@

# The window may not be shown yet when WezTerm starts this script: retry for a few seconds
for ($try = 0; $try -lt 20; $try++) {
    if ([DotsBackdrop]::Apply([uint32]$ProcessId, -not $Light) -gt 0) { break }
    Start-Sleep -Milliseconds 250
}
exit 0
