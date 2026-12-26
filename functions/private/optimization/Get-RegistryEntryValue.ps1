function Get-RegistryEntryValue {
    <#
    .SYNOPSIS
        Reads one registry value. Returns an object with Exists and Value, or $null when it cannot be read.

    .DESCRIPTION
        A missing key or value gives Exists = $false. "(Default)" is the default value of the key. A DWord comes back
        as an unsigned number, because the registry API returns 4294967295 as -1. Text is not expanded (%SystemRoot%
        stays as it is). It never creates a key.

    .PARAMETER Path
        The key, as a PowerShell path (HKCU:\..., HKLM:\...).

    .PARAMETER Name
        The name of the value.

    .EXAMPLE
        (Get-RegistryEntryValue -Path "HKCU:\Control Panel\Desktop" -Name "MenuShowDelay").Value
    #>
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name
    )

    $valueName = $Name
    if ($valueName -eq '(Default)') { $valueName = '' }

    try {
        if (-not (Test-Path -LiteralPath $Path -ErrorAction Stop)) { return [PSCustomObject]@{ Exists = $false; Value = $null } }
        $key = Get-Item -LiteralPath $Path -ErrorAction Stop
        if (@($key.GetValueNames()) -notcontains $valueName) { return [PSCustomObject]@{ Exists = $false; Value = $null } }

        $value = $key.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        if ($value -is [int]) { $value = [System.BitConverter]::ToUInt32([System.BitConverter]::GetBytes($value), 0) }
        return [PSCustomObject]@{ Exists = $true; Value = $value }
    } catch {
        Write-Verbose "Could not read $Path\$($Name): $($_.Exception.Message)"
        return $null
    }
}
