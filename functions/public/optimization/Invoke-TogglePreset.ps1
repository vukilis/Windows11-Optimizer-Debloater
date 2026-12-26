function Invoke-TogglePreset {
    <#

    .SYNOPSIS
        Ticks or unticks the tweaks of an OPTIMIZATION preset. Only one preset can be on: turning one on turns off
        the preset that was on and unticks its tweaks, before it ticks its own.

    .PARAMETER Name
        The preset switch name, which is also its list in preset.json: fastPresetButton, megaPresetButton, ultraPresetButton or laptopPresetButton.

    .EXAMPLE
        Invoke-TogglePreset -Name "ultraPresetButton"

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

    $tabItem = $psform.FindName("Tab3")
    if ($null -eq $tabItem) {
        Write-Warning "TabItem 'Tab3' not found"
        return
    }

    # The presets to apply, in order: first the ones this switch turns off, then this one
    $changes = @()
    if ($isChecked) {
        foreach ($otherName in $script:PresetNames) {
            if ($otherName -eq $Name) { continue }
            $other = Get-Variable -Name "wpf_$otherName" -ValueOnly -ErrorAction SilentlyContinue
            if (-not $other -or -not $other.IsChecked) { continue }

            # Setting IsChecked raises no Click event, so this does not run Invoke-TogglePreset for the other switch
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

        foreach ($key in @($sync.configs.preset.($change.Name))) {
            $checkBox = $tabItem.FindName($key)
            if ($checkBox -is [System.Windows.Controls.CheckBox]) {
                $checkBox.IsChecked = $change.IsChecked
            } else {
                Write-Warning "Preset '$($change.Name)' lists '$key', but the OPTIMIZATION tab has no checkbox with that name"
            }
        }
    }
}
