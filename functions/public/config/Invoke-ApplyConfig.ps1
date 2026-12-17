function Invoke-ApplyConfig {
    <#
    .SYNOPSIS
        Applies a configuration object without launching the GUI (headless -Config and -Preset).
    .DESCRIPTION
        The object has the shape of an exported config file: optional dns, tweaks (tweak name -> $true),
        features, debloatedApps, packageManager and installApps. Invoke-ApplyConfigFile reads it from a file,
        Get-PresetConfig builds it from a preset of preset.json.
    .PARAMETER Config
        The configuration object.
    .PARAMETER Source
        What the configuration comes from, such as "Config file config.json" or "Preset Fast". It is shown in the
        console and names the tweak snapshot.
    .EXAMPLE
        Invoke-ApplyConfig -Config (Get-PresetConfig -Preset Fast) -Source "Preset Fast"
    #>
    param(
        [Parameter(Mandatory=$true)]
        [object]$Config,
        [Parameter(Mandatory=$true)]
        [string]$Source
    )

    Write-Host "Applying configuration from: $Source" -ForegroundColor Cyan

    # Apply DNS settings
    if ($config.PSObject.Properties.Name -contains 'dns' -and $config.dns) {
        Write-Host "Applying DNS: $($config.dns.provider)" -ForegroundColor Yellow
        Invoke-ApplyDNS -Provider $config.dns.provider
    }

    # Apply checked tweaks
    if ($config.PSObject.Properties.Name -contains 'tweaks' -and $config.tweaks) {
        Write-Host "Applying tweaks..." -ForegroundColor Yellow
        # Save the values these tweaks are about to change, so the Restore button of the OPTIMIZATION tab can put them back
        $snapshotTweaks = @($config.tweaks.PSObject.Properties | Where-Object { $_.Value -eq $true } | ForEach-Object { $_.Name })
        Save-TweakSnapshot -TweakNames $snapshotTweaks -Action $Source | Out-Null
        Request-Restart -TweakNames $snapshotTweaks
        foreach ($toggleName in $config.tweaks.PSObject.Properties.Name) {
            if ($config.tweaks.$toggleName -eq $true) {
                Write-Host "  Applying tweak: $toggleName" -ForegroundColor Gray
                # An unknown key (renamed or removed tweak) must not reuse the previous loop's $tweak
                $tweak = $null
                if ($sync.configs.tweaks.PSObject.Properties.Name -contains $toggleName) {
                    $tweak = $sync.configs.tweaks.$toggleName
                } else {
                    Write-Warning "Unknown tweak '$toggleName' in the configuration, skipped."
                }
                if ($tweak) {
                    # Handle ScheduledTask tweaks
                    if ($tweak.PSObject.Properties.Name -contains 'ScheduledTask' -and $tweak.ScheduledTask) {
                        foreach ($task in $tweak.ScheduledTask) {
                            try {
                                Set-ScheduledTaskState -Name $task.Name -State $task.State
                            } catch {
                                Write-Warning "Failed to set scheduled task '$($task.Name)' to $($task.State): $_"
                            }
                        }
                    }

                    # Handle registry tweaks
                    if ($tweak.PSObject.Properties.Name -contains 'registry' -and $tweak.registry) {
                        foreach ($regEntry in $tweak.registry) {
                            try {
                                Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $regEntry.Value
                            } catch {
                                Write-Warning "Failed to apply registry tweak: $_"
                            }
                        }
                    }

                    # Handle service tweaks
                    if ($tweak.PSObject.Properties.Name -contains 'service' -and $tweak.service) {
                        foreach ($service in $tweak.service) {
                            try {
                                Set-WinService -Name $service.Name -StartupType $service.StartupType
                            } catch {
                                Write-Warning "Failed to set service '$($service.Name)' to $($service.StartupType): $_"
                            }
                        }
                    }

                    # Handle InvokeScript tweaks
                    if ($tweak.PSObject.Properties.Name -contains 'InvokeScript' -and $tweak.InvokeScript) {
                        foreach ($script in $tweak.InvokeScript) {
                            Invoke-Scripts -Name $tweak.Content -Script $script
                        }
                    }
                }
            }
        }
    }

    # Apply features
    if ($config.PSObject.Properties.Name -contains 'features' -and $config.features) {
        Write-Host "Applying features..." -ForegroundColor Yellow
        foreach ($featureName in $config.features.PSObject.Properties.Name) {
            if ($config.features.$featureName -eq $true) {
                Write-Host "  Applying feature: $featureName" -ForegroundColor Gray
                # An unknown key (renamed or removed feature) must not reuse the previous loop's $feature
                $feature = $null
                if ($sync.configs.feature.PSObject.Properties.Name -contains $featureName) {
                    $feature = $sync.configs.feature.$featureName
                } else {
                    Write-Warning "Unknown feature '$featureName' in the configuration, skipped."
                }
                if ($feature) {
                    switch ($feature.Type) {
                        "CheckBox" {
                            # Features are handled by their individual functions
                            if ($feature.PSObject.Properties.Name -contains 'InvokeScript' -and $feature.InvokeScript) {
                                foreach ($script in $feature.InvokeScript) {
                                    Invoke-Scripts -Name $feature.Content -Script $script
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    # Apply debloated apps
    if ($config.PSObject.Properties.Name -contains 'debloatedApps' -and $config.debloatedApps) {
        Write-Host "Removing debloated apps..." -ForegroundColor Yellow
        foreach ($appName in $config.debloatedApps) {
            if (-not [string]::IsNullOrEmpty($appName)) {
                Write-Host "  Removing app: $appName" -ForegroundColor.Gray
                Remove-WinDebloatAPPX -Name $appName
            }
        }
    }

    # Install apps
    if ($config.PSObject.Properties.Name -contains 'packageManager' -and $config.PSObject.Properties.Name -contains 'installApps' -and $config.installApps) {
        Write-Host "Installing applications..." -ForegroundColor.Yellow
        $packageManager = $config.packageManager
        foreach ($appId in $config.installApps.PSObject.Properties.Name) {
            if ($config.installApps.$appId -eq $true) {
                Write-Host "  Installing app: $appId via $packageManager" -ForegroundColor.Gray
                $matchingProgram = Invoke-APPX | Where-Object { $_.Id -eq $appId }
                if ($matchingProgram -ne $null) {
                    $packageName = switch ($packageManager) {
                        "choco" { $matchingProgram.Choco }
                        default { $matchingProgram.Winget }
                    }
                    if ($packageName) {
                        Invoke-ManageInstall -PackageManger $packageManager -manage "Installing" -program $matchingProgram -PackageName $packageName
                    }
                }
            }
        }
    }

    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host "  Configuration applied successfully!    " -ForegroundColor Green
    Write-Host "========================================" -ForegroundColor Green

    # Headless mode has no status bar: name what needs a restart in the console
    if ($sync.RestartReasons.Count -gt 0) {
        Write-Host "Restart Windows to finish: $(@($sync.RestartReasons) -join ', ')" -ForegroundColor Yellow
    }
    return $true
}
