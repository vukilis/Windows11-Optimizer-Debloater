function Get-TweakSwitchChanges {
    <#
    .SYNOPSIS
        Lists the switches and dropdowns of a config file that differ from the system.

    .DESCRIPTION
        Reads the optional keys toggles (switch name -> true or false) and dropdowns (dropdown name -> option), which
        Get-TweakSwitchStates wrote. An unknown name, or a value that is not possible, gets a warning and is skipped.
        Returns one object per difference (Name, Type, Value), in tweaks.json order, for Invoke-TweakSwitchChanges.
        A config file from before these keys gives none. It reads only.

    .PARAMETER Config
        The configuration object, as Invoke-ApplyConfig takes it.

    .EXAMPLE
        Get-TweakSwitchChanges -Config (Get-Content .\config.json -Raw | ConvertFrom-Json)
    #>
    param(
        [Parameter(Mandatory)][object]$Config
    )

    $tweaks = $sync.configs.tweaks
    $wanted = @{}
    foreach ($kind in @(@("toggles", "Toggle"), @("dropdowns", "ComboBox"))) {
        $key = $kind[0]
        if (@($Config.PSObject.Properties | ForEach-Object { $_.Name }) -notcontains $key -or -not $Config.$key) { continue }

        foreach ($property in @($Config.$key.PSObject.Properties)) {
            $name = $property.Name
            if ($tweaks.PSObject.Properties.Name -notcontains $name -or $tweaks.$name.Type -ne $kind[1]) {
                Write-Warning "Unknown switch or dropdown '$name' in the configuration, skipped."
                continue
            }
            if ($kind[1] -eq "Toggle") { $valid = $property.Value -is [bool] }
            else { $valid = @($tweaks.$name.ComboItems) -contains "$($property.Value)" }
            if (-not $valid) {
                Write-Warning "'$($property.Value)' is not a value of '$name', skipped."
                continue
            }
            $wanted[$name] = $property.Value
        }
    }

    foreach ($name in $tweaks.PSObject.Properties.Name) {
        if (-not $wanted.ContainsKey($name)) { continue }
        $entry = $tweaks.$name
        if ($entry.Type -eq "Toggle") { $current = Get-TweakToggleState -Entry $entry }
        else { $current = Get-TweakComboSelection -Entry $entry }
        if ($current -eq $wanted[$name]) { continue }
        [PSCustomObject]@{ Name = $name; Type = $entry.Type; Value = $wanted[$name] }
    }
}
