function Invoke-ClearProgramsButton {
    <#

    .SYNOPSIS
        Turns off the INSTALL presets and unticks every app.
    #>

    foreach ($presetName in $script:AppPresetNames) {
        $preset = Get-Variable -Name "wpf_$presetName" -ValueOnly -ErrorAction SilentlyContinue
        if (-not $preset) { continue }
        $preset.IsChecked = $false
    }

    foreach ($checkBox in $script:DynamicAppCheckBoxes.Values) {
        if ($checkBox.IsChecked) {
            $checkBox.IsChecked = $false
        }
    }
    Write-Host "Selection cleared" -ForegroundColor Green
}
