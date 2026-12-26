function Reset-OldTelemetryValues {
    <#
    .SYNOPSIS
        Puts back the Windows defaults of the values that Disable Telemetry set in releases up to 2026.12.26, and no
        longer sets.

    .DESCRIPTION
        Those releases also changed a few performance settings, and Undo wrote wrong defaults for them. The UndoScript of
        DblTelemetry calls this, so Undo cleans up what an earlier release left on the PC.

        It changes a value only when it is still what an earlier release wrote. SystemResponsiveness 0 (applied) or 1
        (undone) marks such a PC: Disable Network Throttling for Multimedia writes 10 there, so the values of that
        tweak and of Larger IRP Stack for Shared Folders are left alone.

    .EXAMPLE
        Reset-OldTelemetryValues
    #>

    $profileKey = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile"
    $serverKey = "HKLM:\SYSTEM\CurrentControlSet\Services\LanmanServer\Parameters"
    $contentKey = "HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager"
    $desktopKey = "HKCU:\Control Panel\Desktop"
    $nduKey = "HKLM:\SYSTEM\CurrentControlSet\Services\Ndu"

    # True when the value exists and is one of the given ones
    $isOneOf = {
        param([string]$Path, [string]$Name, [string[]]$Values)
        $current = Get-RegistryEntryValue -Path $Path -Name $Name
        return ($null -ne $current -and $current.Exists -and $Values -contains "$($current.Value)")
    }

    if (& $isOneOf $profileKey "SystemResponsiveness" @("0", "1")) {
        Set-RegistryValue -Path $profileKey -Name "SystemResponsiveness" -Type "DWord" -Value "20"

        if (& $isOneOf $profileKey "NetworkThrottlingIndex" @("4294967295", "1")) {
            Set-RegistryValue -Path $profileKey -Name "NetworkThrottlingIndex" -Type "DWord" -Value "10"
        }
        if (& $isOneOf $serverKey "IRPStackSize" @("30", "20")) {
            Set-RegistryValue -Path $serverKey -Name "IRPStackSize" -Type "DWord" -Value "<RemoveEntry>"
        }
        if (& $isOneOf $contentKey "ContentDeliveryAllowed" @("0")) {
            Set-RegistryValue -Path $contentKey -Name "ContentDeliveryAllowed" -Type "DWord" -Value "1"
        }
    }

    # Windows keeps this one as text. Best Performance writes 200, so 1 can only be from an earlier release.
    if (& $isOneOf $desktopKey "MenuShowDelay" @("1")) {
        Set-RegistryValue -Path $desktopKey -Name "MenuShowDelay" -Type "String" -Value "400"
    }

    # Undo set the start type of the network usage driver to 1 (System). Windows uses 2 (Automatic).
    if (& $isOneOf $nduKey "Start" @("1")) {
        Set-RegistryValue -Path $nduKey -Name "Start" -Type "DWord" -Value "2"
    }
}
