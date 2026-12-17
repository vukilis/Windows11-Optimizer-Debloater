function Invoke-TweakComboBox {
    <#
    .SYNOPSIS
        Applies the option picked in a dropdown tweak (Type "ComboBox" in tweaks.json), in the background.

    .DESCRIPTION
        Sets each registry entry of the tweak to the picked option's value from its Values map. "<RemoveEntry>"
        deletes the value, and a value that is already gone is skipped instead of reported as an error.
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

        $entry = $sync.configs.tweaks.$TweakName

        # Save the values this dropdown is about to change, for Restore
        Save-TweakSnapshot -TweakNames @($TweakName) -Action "$($entry.Content): $Option" | Out-Null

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
        Request-Restart -TweakNames @($TweakName)
    }

    if ($started) {
        $script:TweakComboState[$Name] = $index
    } else {
        # Another task is still running: show the option that is applied
        $combo.SelectedIndex = $previous
    }
}
