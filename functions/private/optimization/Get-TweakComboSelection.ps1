function Get-TweakComboSelection {
    <#
    .SYNOPSIS
        Returns the option of a dropdown tweak (Type "ComboBox" in tweaks.json) that matches the registry now, or $null.

    .DESCRIPTION
        An option matches when every registry entry of the tweak holds that option's value from its Values map:
        - "<RemoveEntry>" matches a value that is not set;
        - a value equal to the entry's DefaultValue counts as not set, because Windows treats the two the same.
        The first option that matches wins. When none does, the system has a mix that no option sets, and the
        dropdown shows no option. Reads the registry only: it never creates a key.

    .PARAMETER Entry
        The tweak entry from $sync.configs.tweaks.

    .EXAMPLE
        Get-TweakComboSelection -Entry $sync.configs.tweaks.ComboMultiplaneOverlay
    #>
    param(
        [Parameter(Mandatory)]$Entry
    )

    foreach ($option in $Entry.ComboItems) {
        $match = $true

        foreach ($regEntry in $Entry.registry) {
            $expected = "$($regEntry.Values.$option)"

            $actual = $null
            $item = Get-ItemProperty -Path $regEntry.Path -ErrorAction SilentlyContinue
            if ($item -and $item.PSObject.Properties.Name -contains $regEntry.Name) {
                $actual = "$($item.($regEntry.Name))"
            }
            if ($null -ne $actual -and $regEntry.PSObject.Properties.Name -contains 'DefaultValue' -and $actual -eq "$($regEntry.DefaultValue)") {
                $actual = $null
            }

            if ($expected -eq "<RemoveEntry>") { $entryMatches = ($null -eq $actual) }
            else { $entryMatches = ($actual -eq $expected) }

            if (-not $entryMatches) {
                $match = $false
                break
            }
        }

        if ($match) { return $option }
    }

    return $null
}
