function Get-TweakToggleState {
    <#
    .SYNOPSIS
        Returns whether a switch tweak (Type "Toggle" in tweaks.json) is on, from the registry.

    .DESCRIPTION
        The first registry entry that holds its Value (on) or its OriginalValue (off) decides. When none does, the
        DefaultState of the first entry counts. It reads only: it never creates a key.
        A switch with AppxPackage is off when the user does not have that app, whatever the registry holds.

    .PARAMETER Entry
        The tweak entry from $sync.configs.tweaks.

    .EXAMPLE
        Get-TweakToggleState -Entry $sync.configs.tweaks.ToggleDarkMode
    #>
    param(
        [Parameter(Mandatory)]$Entry
    )

    if ($Entry.PSObject.Properties.Name -contains 'AppxPackage' -and -not (Test-AppxInstalled -Name $Entry.AppxPackage)) { return $false }

    $entries = @()
    if ($Entry.PSObject.Properties.Name -contains 'registry') { $entries = @($Entry.registry | Where-Object { $_ }) }

    foreach ($regEntry in $entries) {
        $value = $null
        $item = Get-ItemProperty -Path $regEntry.Path -ErrorAction SilentlyContinue
        if ($item -and $item.PSObject.Properties[$regEntry.Name]) { $value = $item.PSObject.Properties[$regEntry.Name].Value }
        if ($null -eq $value) { continue }

        if ($value -eq $regEntry.Value) { return $true }
        if ($value -eq $regEntry.OriginalValue) { return $false }
    }

    if ($entries.Count -gt 0 -and $entries[0].PSObject.Properties.Name -contains 'DefaultState') {
        return ("$($entries[0].DefaultState)" -eq "true")
    }
    return $false
}
