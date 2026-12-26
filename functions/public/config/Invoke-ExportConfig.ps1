function Invoke-ExportConfig {
    <#
    .SYNOPSIS
        Exports current configuration to a JSON file.
    #>

    $config = @{}

    # Export checked apps
    $installApps = @{}
    if ($wpf_PkgMgrWinget.IsChecked) {
        $packageManager = "winget"
    } elseif ($wpf_PkgMgrChoco.IsChecked) {
        $packageManager = "choco"
    } else {
        $packageManager = "winget"
    }
    foreach ($appId in $script:DynamicAppCheckBoxes.Keys) {
        $checkBox = $script:DynamicAppCheckBoxes[$appId]
        if ($checkBox -and $checkBox.IsChecked) {
            $installApps[$appId] = $true
        }
    }
    $config.packageManager = $packageManager
    $config.installApps = $installApps

    # Export checked tweaks
    $config.tweaks = @{}
    foreach ($toggleName in $sync.configs.tweaks.PSObject.Properties.Name) {
        $tweak = $sync.configs.tweaks.$toggleName
        $controlVar = Get-Variable -Name "wpf_$toggleName" -ErrorAction SilentlyContinue
        if ($controlVar -and $controlVar.Value -is [System.Windows.Controls.CheckBox]) {
            if ($controlVar.Value.IsChecked) {
                $config.tweaks[$toggleName] = $true
            }
        }
    }

    # Export DNS settings
    if ($wpf_ddlDNS.SelectedItem) {
        $config.dns = @{
            provider = $wpf_ddlDNS.SelectedItem.Content
        }
    }

    # Export the switches and dropdowns, as they are on the system
    $switches = Get-TweakSwitchStates
    $config.toggles = $switches.toggles
    $config.dropdowns = $switches.dropdowns

    # Export the update mode. The Windows default is left out, so that the file does not reset the update policies
    # of the PC it is applied to. An ended pause that still keeps updates off is no mode to apply: the user is told below.
    $updateMode = Get-UpdateMode
    if ($updateMode -ne "default" -and $updateMode -ne "pauseExpired") { $config.updates = @{ mode = $updateMode } }

    # Export features
    $config.features = @{}
    foreach ($featureName in $sync.configs.feature.PSObject.Properties.Name) {
        $feature = $sync.configs.feature.$featureName
        if ($global:FeatureControls.ContainsKey($featureName)) {
            if ($global:FeatureControls[$featureName].IsChecked) {
                $config.features[$featureName] = $true
            }
        }
    }

    # Export Debloated Apps
    $config.debloatedApps = @()
    $DblSelectPanel = $psform.FindName("SetDebloat")
    if ($DblSelectPanel -and $DblSelectPanel.Children.Count -gt 0) {
        foreach ($child in $DblSelectPanel.Children) {
            if ($child -is [Windows.Controls.Label]) {
                $appName = $child.Content
                if (-not [string]::IsNullOrEmpty($appName)) {
                    $config.debloatedApps += $appName
                }
            }
        }
    }

    # Save to file
    $saveFileDialog = New-Object Microsoft.Win32.SaveFileDialog
    $saveFileDialog.Filter = "JSON files (*.json)|*.json|All files (*.*)|*.*"
    $saveFileDialog.FileName = "config.json"
    $saveFileDialog.DefaultExt = "json"
    
    if ($saveFileDialog.ShowDialog() -eq $true) {
        $config | ConvertTo-Json -Depth 10 | Out-File -FilePath $saveFileDialog.FileName -Encoding UTF8
        Write-Host "Configuration exported to: $($saveFileDialog.FileName)" -ForegroundColor Green
        if ($updateMode -eq "pauseExpired") {
            $button = Get-UpdatePauseButton
            Write-Warning "The file has no Windows Update mode: the pause has ended, but automatic updates are still off. Press '$button' on the Updates page to turn them on again, then export again."
            Show-TaskStatusNotice -Mode Warning -Seconds 20 -Text "Exported without an update mode: updates are still off after a pause that has ended. Press '$button' on the Updates page."
        } else {
            Show-TaskStatusNotice -Text "Configuration exported to $($saveFileDialog.FileName)"
        }
    }
}
