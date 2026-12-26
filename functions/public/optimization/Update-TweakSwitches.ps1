function Update-TweakSwitches {
    <#
    .SYNOPSIS
        Reads the switches and dropdowns of the OPTIMIZATION tab again, so they match the system. UI thread only.

    .DESCRIPTION
        Call it after something else than the controls themselves changed them: Restore, or a config import. It applies
        nothing: a switch reacts only to a click, and a dropdown's state is set before its selection.

    .EXAMPLE
        Update-TweakSwitches
    #>

    Get-ToggleStatus
    foreach ($name in $sync.configs.tweaks.PSObject.Properties.Name) {
        $entry = $sync.configs.tweaks.$name
        if ($entry.Type -ne "ComboBox") { continue }
        $combo = $psform.FindName($name)
        if ($combo -isnot [System.Windows.Controls.ComboBox]) { continue }

        $selected = Get-TweakComboSelection -Entry $entry
        $index = -1
        if ($null -ne $selected) { $index = [array]::IndexOf(@($entry.ComboItems), $selected) }
        # Set the state first, so Invoke-TweakComboBox sees no new choice and applies nothing
        $script:TweakComboState[$name] = $index
        $combo.SelectedIndex = $index
    }
}
