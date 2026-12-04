function Invoke-LoadNativeMethods {
    <#
    .SYNOPSIS
        Loads native Windows method types once and caches them.

    .PARAMETER Type
        The name of the native method type to load. Valid values: RefreshSystem, SystemParamInfo, VisualEffects.
        VisualEffects loads the VisualEffectsNative class, with the SystemParametersInfo overloads that
        Update-VisualEffects needs: a value passed in pvParam, and an ANIMATIONINFO structure.

    .EXAMPLE
        Invoke-LoadNativeMethods -Type RefreshSystem
    #>
    param (
        [Parameter(Mandatory)]
        [ValidateSet('RefreshSystem', 'SystemParamInfo', 'VisualEffects')]
        [string]$Type
    )

    switch ($Type) {
        'RefreshSystem' {
            if (-not [type]::GetType('RefreshSystem')) {
                Add-Type @"
using System;
using System.Runtime.InteropServices;
public class RefreshSystem {
    [DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
"@
            }
        }
        'SystemParamInfo' {
            if (-not [type]::GetType('SystemParamInfo')) {
                Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public class SystemParamInfo {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
'@
            }
        }
        'VisualEffects' {
            if (-not ('VisualEffectsNative' -as [type])) {
                Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class VisualEffectsNative {
    [StructLayout(LayoutKind.Sequential)]
    public struct ANIMATIONINFO {
        public uint cbSize;
        public int iMinAnimate;
    }

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, IntPtr pvParam, uint fWinIni);

    [DllImport("user32.dll", SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool SystemParametersInfo(uint uiAction, uint uiParam, ref ANIMATIONINFO pvParam, uint fWinIni);
}
'@
            }
        }
    }
}


