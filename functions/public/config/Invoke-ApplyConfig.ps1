function Invoke-ApplyConfig {
    <#
    .SYNOPSIS
        Applies a configuration object without launching the GUI (headless -Config and -Preset).
    .DESCRIPTION
        The object has the shape of an exported config file: optional dns, tweaks (tweak name -> $true),
        toggles (switch name -> on or off), dropdowns (dropdown name -> option), updates (mode), features, debloatedApps,
        packageManager and installApps. The switches and dropdowns come before the tweaks, so a ticked tweak wins when both
        set the same value. The tweaks run in tweaks.json order, whatever their order in the object, and
        Restart Computer (DblRestartPC) comes after everything else. Invoke-ApplyConfigFile reads it from a file,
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

    # The results of the debloat and install steps, summed up at the end
    $removeResults = @()
    $installResults = @()

    $fields = @($config.PSObject.Properties | ForEach-Object { $_.Name })

    # The tweaks to apply, in the order they must run in. Restart Computer waits until everything else is done.
    $tweakNames = @()
    if ($fields -contains 'tweaks' -and $config.tweaks) {
        $tweakNames = @(Get-TweakRunOrder -Names @($config.tweaks.PSObject.Properties | Where-Object { $_.Value -eq $true } | ForEach-Object { $_.Name }))
    }
    $restartAtEnd = $tweakNames -contains "DblRestartPC"
    $tweakNames = @($tweakNames | Where-Object { $_ -ne "DblRestartPC" })

    # Save the values that the tweaks, switches and dropdowns can change, so the Restore button of the OPTIMIZATION tab
    # can put them back
    $snapshotNames = @($tweakNames)
    foreach ($key in "toggles", "dropdowns") {
        if ($fields -contains $key -and $config.$key) { $snapshotNames += @($config.$key.PSObject.Properties | ForEach-Object { $_.Name }) }
    }
    if ($snapshotNames.Count -gt 0) { Save-TweakSnapshot -TweakNames $snapshotNames -Action $Source | Out-Null }

    # Windows Update. "Disable updates" comes last, because features and apps can need the update services. The other
    # modes come first, because they reset values that the switches and tweaks set.
    $updateMode = ""
    if ($fields -contains 'updates' -and $config.updates -and $config.updates.PSObject.Properties.Name -contains 'mode') { $updateMode = "$($config.updates.mode)" }
    if ($updateMode -and $updateMode -ne "disable") {
        Write-Host "Applying update mode: $updateMode" -ForegroundColor Yellow
        Invoke-UpdateMode -Mode $updateMode
    }

    # Apply DNS settings
    if ($fields -contains 'dns' -and $config.dns) {
        Write-Host "Applying DNS: $($config.dns.provider)" -ForegroundColor Yellow
        Invoke-ApplyDNS -Provider $config.dns.provider
    }

    # Apply the switches and dropdowns that differ from the system. Before the tweaks, because some set the same
    # values: a ticked tweak wins over the state its switch had when the file was exported.
    $changes = @(Get-TweakSwitchChanges -Config $config)
    if ($changes.Count -gt 0) {
        Write-Host "Applying $($changes.Count) switch(es) and dropdown(s)..." -ForegroundColor Yellow
        Invoke-TweakSwitchChanges -Changes $changes
    }

    # Apply checked tweaks
    if ($tweakNames.Count -gt 0) {
        Write-Host "Applying tweaks..." -ForegroundColor Yellow
        Request-Restart -TweakNames $tweakNames
        foreach ($tweakName in $tweakNames) {
            Write-Host "  Applying tweak: $tweakName" -ForegroundColor Gray
            $tweak = $sync.configs.tweaks.$tweakName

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

    # Apply features
    if ($fields -contains 'features' -and $config.features) {
        Write-Host "Applying features..." -ForegroundColor Yellow
        foreach ($featureName in @($config.features.PSObject.Properties | Where-Object { $_.Value -eq $true } | ForEach-Object { $_.Name })) {
            if ($sync.configs.feature.PSObject.Properties.Name -contains $featureName) {
                Invoke-FeatureEntry -Name $featureName
            } else {
                Write-Warning "Unknown feature '$featureName' in the configuration, skipped."
            }
        }
    }

    # Apply debloated apps
    if ($config.PSObject.Properties.Name -contains 'debloatedApps' -and $config.debloatedApps) {
        Write-Host "Removing debloated apps..." -ForegroundColor Yellow
        $appxNames = @($config.debloatedApps | Where-Object { -not [string]::IsNullOrEmpty($_) })
        $removeResults = @(Invoke-RemoveAppxPackages -Names $appxNames)
    }

    # Install apps
    if ($config.PSObject.Properties.Name -contains 'packageManager' -and $config.PSObject.Properties.Name -contains 'installApps' -and $config.installApps) {
        Write-Host "Installing applications..." -ForegroundColor Yellow
        $packageManager = if ($config.packageManager -eq "choco") { "choco" } else { "winget" }
        $catalog = @(Invoke-APPX)
        $packages = New-Object System.Collections.Generic.List[object]
        $skipped = New-Object System.Collections.Generic.List[object]
        foreach ($appId in $config.installApps.PSObject.Properties.Name) {
            if ($config.installApps.$appId -eq $true) {
                $program = $catalog | Where-Object { $_.Id -eq $appId } | Select-Object -First 1
                if (-not $program) {
                    Write-Warning "Unknown app '$appId' in the configuration, skipped."
                    $skipped.Add([PSCustomObject]@{ Name = $appId; Outcome = "Failed"; Reason = "not in the app list"; Item = $null })
                    continue
                }
                $packageName = if ($packageManager -eq "choco") { $program.Choco } else { $program.Winget }
                if (-not $packageName) {
                    Write-Warning "$($program.Name) has no $packageManager package, skipped."
                    $skipped.Add([PSCustomObject]@{ Name = $program.Name; Outcome = "Failed"; Reason = "it has no $packageManager package"; Item = $null })
                    continue
                }
                $packages.Add([PSCustomObject]@{ Name = $program.Name; PackageManager = $packageManager; PackageName = $packageName })
            }
        }
        $installResults = @(Invoke-ManagePackages -Packages $packages.ToArray() -Manage "Installing") + $skipped.ToArray()
    }

    if ($updateMode -eq "disable") {
        Write-Host "Applying update mode: disable" -ForegroundColor Yellow
        Invoke-UpdateMode -Mode $updateMode
    }

    $failedCount = @(@($removeResults) + @($installResults) | Where-Object { $_ -and $_.Outcome -eq "Failed" }).Count
    if ($failedCount -gt 0) {
        Write-Host "`n========================================" -ForegroundColor Yellow
        Write-Host "  Configuration applied, but $failedCount app(s) failed" -ForegroundColor Yellow
        Write-Host "========================================" -ForegroundColor Yellow
    } else {
        Write-Host "`n========================================" -ForegroundColor Green
        Write-Host "  Configuration applied successfully!    " -ForegroundColor Green
        Write-Host "========================================" -ForegroundColor Green
    }
    if ($removeResults.Count -gt 0) { Write-ResultSummary -Results $removeResults -Action "Removing" }
    if ($installResults.Count -gt 0) { Write-ResultSummary -Results $installResults -Action "Installing" }

    # Headless mode has no status bar: name what needs a restart in the console
    if ($sync.RestartReasons.Count -gt 0) {
        Write-Host "Restart Windows to finish: $(@($sync.RestartReasons) -join ', ')" -ForegroundColor Yellow
    }

    # Restart Computer was ticked: nothing runs after this
    if ($restartAtEnd) { Invoke-RestartWindows | Out-Null }
    return $true
}
