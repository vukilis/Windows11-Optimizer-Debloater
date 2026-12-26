function Get-ToggleStatus {
    <#
    .SYNOPSIS
        Sets every switch of the OPTIMIZATION tab to its state on the system (Get-TweakToggleState). UI thread only.
    #>

    foreach ($key in $sync.configs.tweaks.PSObject.Properties.Name) {
        $entry = $sync.configs.tweaks.$key
        if ($entry.Type -ne "Toggle") { continue }

        $control = $psform.FindName($key)
        if (-not $control -or $control -isnot [System.Windows.Controls.Primitives.ToggleButton]) { continue }

        $control.IsChecked = [bool](Get-TweakToggleState -Entry $entry)
    }
}

Get-ToggleStatus
