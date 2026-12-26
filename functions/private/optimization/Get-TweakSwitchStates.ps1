function Get-TweakSwitchStates {
    <#
    .SYNOPSIS
        Reads every switch and dropdown tweak from the registry, for the config export.

    .DESCRIPTION
        Returns an object with toggles (switch name -> on or off) and dropdowns (dropdown name -> option). A dropdown
        whose values match no option is left out. It reads only.

    .EXAMPLE
        (Get-TweakSwitchStates).toggles.ToggleDarkMode
    #>

    $toggles = [ordered]@{}
    $dropdowns = [ordered]@{}
    foreach ($name in $sync.configs.tweaks.PSObject.Properties.Name) {
        $entry = $sync.configs.tweaks.$name
        if ($entry.Type -eq "Toggle") {
            $toggles[$name] = [bool](Get-TweakToggleState -Entry $entry)
        } elseif ($entry.Type -eq "ComboBox") {
            $option = Get-TweakComboSelection -Entry $entry
            if ($null -ne $option) { $dropdowns[$name] = [string]$option }
        }
    }
    return [PSCustomObject]@{ toggles = $toggles; dropdowns = $dropdowns }
}
