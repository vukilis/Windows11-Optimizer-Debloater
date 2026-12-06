function Invoke-ToggleAppPreset {
    <#

    .SYNOPSIS
        Ticks or unticks the apps of an INSTALL preset. Only one preset can be on: turning one on turns off
        the preset that was on and unticks its apps, before it ticks its own.

    .DESCRIPTION
        An app that cannot be installed with the selected package manager (its checkbox is disabled) is not ticked.

    .PARAMETER Name
        The preset switch name, which is also its list in appPreset.json: litePresetButton, devPresetButton or gamingPresetButton.

    .EXAMPLE
        Invoke-ToggleAppPreset -Name "devPresetButton"

    #>
    param (
        [Parameter(Mandatory)]
        [string]$Name
    )

    $toggle = Get-Variable -Name "wpf_$Name" -ValueOnly -ErrorAction SilentlyContinue
    if (-not $toggle) {
        Write-Warning "Preset switch '$Name' not found"
        return
    }
    $isChecked = [bool]$toggle.IsChecked

    # The presets to apply, in order: first the ones this switch turns off, then this one
    $changes = @()
    if ($isChecked) {
        foreach ($otherName in $script:AppPresetNames) {
            if ($otherName -eq $Name) { continue }
            $other = Get-Variable -Name "wpf_$otherName" -ValueOnly -ErrorAction SilentlyContinue
            if (-not $other -or -not $other.IsChecked) { continue }

            # Setting IsChecked raises no Click event, so this does not run Invoke-ToggleAppPreset for the other switch
            $other.IsChecked = $false
            $changes += [PSCustomObject]@{ Name = $otherName; IsChecked = $false }
        }
    }
    $changes += [PSCustomObject]@{ Name = $Name; IsChecked = $isChecked }

    foreach ($change in $changes) {
        $label = $change.Name -replace 'PresetButton$', ''
        if ($change.IsChecked) {
            Write-Host "Enabling $label preset" -ForegroundColor Green
        } else {
            Write-Host "Disabling $label preset" -ForegroundColor Red
        }

        foreach ($id in @($sync.configs.appPreset.($change.Name))) {
            if (-not $script:DynamicAppCheckBoxes.ContainsKey($id)) {
                Write-Warning "Preset '$($change.Name)' lists '$id', but the INSTALL tab has no app with that id"
                continue
            }
            $checkBox = $script:DynamicAppCheckBoxes[$id]
            if ($change.IsChecked -and -not $checkBox.IsEnabled) { continue }
            $checkBox.IsChecked = $change.IsChecked
        }
    }
}
