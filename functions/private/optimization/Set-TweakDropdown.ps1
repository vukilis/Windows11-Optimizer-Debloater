function Set-TweakDropdown {
    <#
    .SYNOPSIS
        Applies an option of a dropdown tweak (Type "ComboBox" in tweaks.json) to the system.

    .DESCRIPTION
        Sets each registry entry of the tweak to the option's value from its Values map. "<RemoveEntry>" deletes the
        value, and a value that is already gone is skipped. Then it records a restart when the tweak needs one. It
        touches no controls, so it runs in a background task. The caller saves the tweak snapshot first.

    .PARAMETER Name
        The key in tweaks.json.

    .PARAMETER Option
        One of the tweak's ComboItems.

    .EXAMPLE
        Set-TweakDropdown -Name ComboDnsOverHttps -Option Require
    #>
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Option
    )

    $entry = $sync.configs.tweaks.$Name
    Write-Host "$($entry.Content): $Option" -ForegroundColor Green

    foreach ($regEntry in $entry.registry) {
        $value = $regEntry.Values.$Option

        if ($value -eq "<RemoveEntry>") {
            $current = Get-ItemProperty -Path $regEntry.Path -Name $regEntry.Name -ErrorAction SilentlyContinue
            if ($null -eq $current) {
                Write-Host "$($regEntry.Path)\$($regEntry.Name) is not set, nothing to remove"
                continue
            }
        }

        Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $value
    }

    # A dropdown with "RequiresRestart": true shows the "Restart needed" notice
    Request-Restart -TweakNames @($Name)
}
