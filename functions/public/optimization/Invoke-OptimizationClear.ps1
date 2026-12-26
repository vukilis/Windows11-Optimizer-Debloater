function Invoke-OptimizationClear {
    Write-Host "Clearing all checkboxes in the optimization form..." -ForegroundColor Cyan
    
    foreach ($presetName in $script:PresetNames) {
        $preset = Get-Variable -Name "wpf_$presetName" -ValueOnly -ErrorAction SilentlyContinue
        if (-not $preset) { continue }
        $preset.IsChecked = $false
    }

    foreach ($key in $sync.configs.tweaks.PSObject.Properties.Name) {
        $tweak = $sync.configs.tweaks.$key
        $ctrl  = $psform.FindName($key)

        if ($ctrl -is [System.Windows.Controls.CheckBox]) {
            if ($ctrl.IsChecked) {
                # Write-Host "Unchecking: $key" -ForegroundColor Yellow
                $ctrl.IsChecked = $false
            }
        }
    }

    # The "Partly applied" marks of Detect applied
    Set-TweakPartialMark
}


