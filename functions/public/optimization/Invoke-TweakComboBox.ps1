function Invoke-TweakComboBox {
    <#
    .SYNOPSIS
        Applies the option picked in a dropdown tweak (Type "ComboBox" in tweaks.json), in the background.

    .DESCRIPTION
        Saves a tweak snapshot, then sets the registry entries of the tweak (Set-TweakDropdown).
        When another background task is still running, the dropdown goes back to the option last applied, so it
        keeps matching the system. Setting the selection back runs this handler again, which then returns at once.
        Runs on the UI thread from the SelectionChanged handler that Initialize-TweakComboBoxes connects.

    .PARAMETER Name
        Name of the ComboBox, which is also the tweak's key in tweaks.json.

    .EXAMPLE
        Invoke-TweakComboBox -Name ComboMultiplaneOverlay
    #>
    param(
        [Parameter(Mandatory)][string]$Name
    )

    $combo = $psform.FindName($Name)
    if (-not $combo) { return }

    $index = $combo.SelectedIndex
    $previous = -1
    if ($script:TweakComboState.ContainsKey($Name)) { $previous = $script:TweakComboState[$Name] }
    if ($index -lt 0 -or $index -eq $previous) { return }   # no option, or the selection was just put back

    $entry = $sync.configs.tweaks.$Name
    $option = @($entry.ComboItems)[$index]
    $action = "$($entry.Content): $option"

    $started = Start-BackgroundTask -Name $action -ArgumentList @{ TweakName = $Name; Option = $option } -ScriptBlock {
        param($TweakName, $Option)

        # Save the values this dropdown is about to change, for Restore
        Save-TweakSnapshot -TweakNames @($TweakName) -Action "$($sync.configs.tweaks.$TweakName.Content): $Option" | Out-Null
        Set-TweakDropdown -Name $TweakName -Option $Option
    }

    if ($started) {
        $script:TweakComboState[$Name] = $index
    } else {
        # Another task is still running: show the option that is applied
        $combo.SelectedIndex = $previous
    }
}
