function Invoke-LoadNativeMethods {
    <#
    .SYNOPSIS
        Loads native Windows method types once and caches them.

    .PARAMETER Type
        The name of the native method type to load. Valid values: RefreshSystem, SystemParamInfo, VisualEffects,
        GroupPolicy (the LocalGroupPolicy class, for Set-GroupPolicyValue).
        VisualEffects loads the VisualEffectsNative class, with the SystemParametersInfo overloads that
        Update-VisualEffects needs: a value passed in pvParam, and an ANIMATIONINFO structure.

    .EXAMPLE
        Invoke-LoadNativeMethods -Type RefreshSystem
    #>
    param (
        [Parameter(Mandatory)]
        [ValidateSet('RefreshSystem', 'SystemParamInfo', 'VisualEffects', 'GroupPolicy')]
        [string]$Type
    )

    switch ($Type) {
        'RefreshSystem' {
            if (-not ('RefreshSystem' -as [type])) {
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
            if (-not ('SystemParamInfo' -as [type])) {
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
        'GroupPolicy' {
            if (-not ('LocalGroupPolicy' -as [type])) {
                Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
using Microsoft.Win32;
using Microsoft.Win32.SafeHandles;

[ComImport, Guid("EA502723-A23D-11d1-A7D3-0000F87571E3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IGroupPolicyObject {
    // Every method up to GetRegistryKey must be here, in this order (gpedit.h)
    void New([MarshalAs(UnmanagedType.LPWStr)] string domain, [MarshalAs(UnmanagedType.LPWStr)] string name, uint flags);
    void OpenDSGPO([MarshalAs(UnmanagedType.LPWStr)] string path, uint flags);
    void OpenLocalMachineGPO(uint flags);
    void OpenRemoteMachineGPO([MarshalAs(UnmanagedType.LPWStr)] string computer, uint flags);
    void Save([MarshalAs(UnmanagedType.Bool)] bool machine, [MarshalAs(UnmanagedType.Bool)] bool add, ref Guid extension, ref Guid app);
    void Delete();
    void GetName(IntPtr text, int length);
    void GetDisplayName(IntPtr text, int length);
    void SetDisplayName([MarshalAs(UnmanagedType.LPWStr)] string name);
    void GetPath(IntPtr text, int length);
    void GetDSPath(uint section, IntPtr text, int length);
    void GetFileSysPath(uint section, IntPtr text, int length);
    void GetRegistryKey(uint section, out IntPtr key);
}

public static class LocalGroupPolicy {
    const uint LoadRegistry = 1;
    const uint MachineSection = 2;

    public static void SetNumber(string key, string name, int value) { Change(key, name, value); }
    public static void RemoveValue(string key, string name) { Change(key, name, null); }

    static void Change(string key, string name, int? value) {
        object instance = Activator.CreateInstance(Type.GetTypeFromCLSID(new Guid("EA502722-A23D-11d1-A7D3-0000F87571E3")));
        try {
            IGroupPolicyObject policy = (IGroupPolicyObject)instance;
            policy.OpenLocalMachineGPO(LoadRegistry);
            IntPtr handle;
            policy.GetRegistryKey(MachineSection, out handle);
            using (RegistryKey root = RegistryKey.FromHandle(new SafeRegistryHandle(handle, true))) {
                if (value.HasValue) {
                    using (RegistryKey target = root.CreateSubKey(key)) { target.SetValue(name, value.Value, RegistryValueKind.DWord); }
                } else {
                    using (RegistryKey target = root.OpenSubKey(key, true)) { if (target != null) { target.DeleteValue(name, false); } }
                }
            }
            Guid registryExtension = new Guid("35378EAC-683F-11D2-A89A-00C04FBBCFA2");
            Guid editor = new Guid("8FC0B734-A0E1-11D1-A7D3-0000F87571E3");
            policy.Save(true, true, ref registryExtension, ref editor);
        } finally {
            Marshal.FinalReleaseComObject(instance);
        }
    }
}
'@
            }
        }
    }
}


