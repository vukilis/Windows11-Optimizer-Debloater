function Invoke-ImportConfig {
    <#
    .SYNOPSIS
        Imports configuration from a JSON file and applies it to the UI.

    .DESCRIPTION
        Apps, tweaks, features and the removal list are only selected; nothing runs until the user presses their
        button. The switches and dropdowns (toggles and dropdowns in the file) apply at once, as they do on a click:
        only the ones that differ from the system, in one background task, after one tweak snapshot.
    #>

    $openFileDialog = New-Object Microsoft.Win32.OpenFileDialog
    $openFileDialog.Filter = "JSON files (*.json)|*.json|All files (*.*)|*.*"
    $openFileDialog.FileName = "config.json"
    $openFileDialog.DefaultExt = "json"

    if ($openFileDialog.ShowDialog() -ne $true) {
        return
    }

    $configPath = $openFileDialog.FileName

    try {
        $config = Get-Content -Path $configPath -Raw -ErrorAction Stop | ConvertFrom-Json
    } catch {
        Write-Warning "Failed to parse config file: $_"
        Show-TaskStatusNotice -Mode Failed -Text "Import configuration: $configPath could not be read, see the console"
        return
    }

    Write-Host "Importing configuration from: $configPath" -ForegroundColor Cyan

    # Reset all apps
    foreach ($appId in $script:DynamicAppCheckBoxes.Keys) {
        $script:DynamicAppCheckBoxes[$appId].IsChecked = $false
    }

    # Reset all tweaks
    foreach ($toggleName in $sync.configs.tweaks.PSObject.Properties.Name) {
        $controlVar = Get-Variable -Name "wpf_$toggleName" -ErrorAction SilentlyContinue
        if ($controlVar -and $controlVar.Value -is [System.Windows.Controls.CheckBox]) {
            $controlVar.Value.IsChecked = $false
        }
    }

    # Reset all features
    foreach ($featureControl in $global:FeatureControls.Values) {
        $featureControl.IsChecked = $false
    }

    # Import package manager
    if ($config.PSObject.Properties.Name -contains 'packageManager') {
        if ($config.packageManager -eq "choco") {
            $wpf_PkgMgrChoco.IsChecked = $true
            $wpf_PkgMgrWinget.IsChecked = $false
        } else {
            $wpf_PkgMgrWinget.IsChecked = $true
            $wpf_PkgMgrChoco.IsChecked = $false
        }
    }

    # Import install apps
    if ($config.PSObject.Properties.Name -contains 'installApps' -and $config.installApps) {
        foreach ($appId in $config.installApps.PSObject.Properties.Name) {
            if ($config.installApps.$appId -eq $true) {
                $checkBox = $script:DynamicAppCheckBoxes[$appId]
                if ($checkBox) {
                    $checkBox.IsChecked = $true
                }
            }
        }
    }

    # Import tweaks
    if ($config.PSObject.Properties.Name -contains 'tweaks' -and $config.tweaks) {
        foreach ($toggleName in $config.tweaks.PSObject.Properties.Name) {
            if ($config.tweaks.$toggleName -eq $true) {
                $controlVar = Get-Variable -Name "wpf_$toggleName" -ErrorAction SilentlyContinue
                if ($controlVar -and $controlVar.Value -is [System.Windows.Controls.CheckBox]) {
                    $controlVar.Value.IsChecked = $true
                }
            }
        }
    }

    # Import DNS settings
    if ($config.PSObject.Properties.Name -contains 'dns' -and $config.dns) {
        if ($config.dns.provider) {
            $dnsFound = $false
            foreach ($item in $wpf_ddlDNS.Items) {
                if ($item.Content -eq $config.dns.provider) {
                    $wpf_ddlDNS.SelectedItem = $item
                    $dnsFound = $true
                    break
                }
            }
            if (-not $dnsFound) {
                Write-Warning "Unknown DNS provider: $($config.dns.provider). The DNS selection was not changed."
            }
        }
    }

    # Import features
    if ($config.PSObject.Properties.Name -contains 'features' -and $config.features) {
        foreach ($featureName in $config.features.PSObject.Properties.Name) {
            if ($config.features.$featureName -eq $true) {
                if ($global:FeatureControls.ContainsKey($featureName)) {
                    $global:FeatureControls[$featureName].IsChecked = $true
                }
            }
        }
    }

    # Import debloated apps
    if ($config.PSObject.Properties.Name -contains 'debloatedApps' -and $config.debloatedApps) {
        $DblSelectPanel = $psform.FindName("SetDebloat")
        $DblGetPanel = $psform.FindName("GetDebloat")
        if ($DblSelectPanel -and $DblGetPanel) {
            $DblSelectPanel.Children.Clear()
            foreach ($appName in $config.debloatedApps) {
                if (-not [string]::IsNullOrEmpty($appName)) {
                    Add-DebloatListEntry -Name $appName
                    foreach ($child in $DblGetPanel.Children) {
                        if ($child -is [System.Windows.Controls.CheckBox] -and $child.Content -eq $appName) {
                            $child.IsChecked = $true
                            break
                        }
                    }
                }
            }
        }
    }

    # The buttons of the UPDATES tab act at once and show no state, so the mode is only named here (-Config applies it)
    $updateHint = ""
    if ($config.PSObject.Properties.Name -contains 'updates' -and $config.updates -and $config.updates.PSObject.Properties.Name -contains 'mode') {
        $buttons = @{ default = "Restore defaults"; pause = "Pause for 5 weeks"; fixes = "Fix Windows Update"; disable = "Disable updates"; security = "Apply recommended" }
        $mode = "$($config.updates.mode)"
        if ($buttons.ContainsKey($mode)) {
            $updateHint = " Windows Update was not changed: the file wants '$($buttons[$mode])' on the Updates page."
        } else {
            Write-Warning "Unknown update mode '$mode' in the configuration, skipped."
        }
    }

    Write-Host "Configuration imported successfully!$updateHint" -ForegroundColor Green

    # The switches and dropdowns show the state of the system, so the ones that differ are applied now
    $changes = @(Get-TweakSwitchChanges -Config $config)
    if ($changes.Count -eq 0) {
        $mode = if ($updateHint) { "Warning" } else { "Completed" }
        Show-TaskStatusNotice -Mode $mode -Text "Configuration imported from $configPath.$updateHint"
        return
    }

    $fileName = [System.IO.Path]::GetFileName($configPath)
    $started = Start-BackgroundTask -Name "Import switches" -ArgumentList @{ Changes = $changes; Action = "Import $fileName" } -State @{ Count = $changes.Count; Hint = $updateHint } -ScriptBlock {
        param($Changes, $Action)
        Write-TaskProgress "Saving a snapshot"
        Save-TweakSnapshot -TweakNames @($Changes | ForEach-Object { $_.Name }) -Action $Action | Out-Null
        Invoke-TweakSwitchChanges -Changes $Changes
    } -OnComplete {
        param($Task)
        # Also when it was cancelled part way: show what the system has now
        Update-TweakSwitches
        if ($Task.Status -eq "Completed" -and $Task.Warnings -eq 0) {
            $mode = if ($Task.State.Hint) { "Warning" } else { "Completed" }
            Show-TaskStatusNotice -Mode $mode -Text "Configuration imported, $($Task.State.Count) switch(es) and dropdown(s) set.$($Task.State.Hint)"
        }
    }
    if (-not $started) {
        Write-Host "The switches and dropdowns of the file were not applied. Import it again when the running task has finished." -ForegroundColor Yellow
    }
}
