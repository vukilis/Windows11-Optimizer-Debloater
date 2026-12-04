function Invoke-GetInstalledTweaks {
    <#
    .SYNOPSIS
        Checks all tweaks that were previously applied by checking actual system state (registry, scheduled tasks, services).

    .DESCRIPTION
        The system state is read in the background runspace. The checkboxes are updated on the UI
        thread when the check has finished.
    #>

    # Only tweaks with a CheckBox on the OPTIMIZATION tab can be shown; find them on the UI thread
    $checkBoxes = @{}
    $skippedCount = 0
    foreach ($toggleName in $sync.configs.tweaks.PSObject.Properties.Name) {
        $controlVar = Get-Variable -Name "wpf_$toggleName" -ErrorAction SilentlyContinue
        if ($controlVar -and $controlVar.Value -is [System.Windows.Controls.CheckBox]) {
            $checkBoxes[$toggleName] = $controlVar.Value
        } else {
            $skippedCount++
        }
    }

    $tweakNames = @($checkBoxes.Keys)
    Start-BackgroundTask -Name "Detect applied tweaks" -ArgumentList @{ TweakNames = $tweakNames } -State @{ CheckBoxes = $checkBoxes; SkippedCount = $skippedCount } -ScriptBlock {
        param($TweakNames)

        $appliedTweaks = New-Object System.Collections.Generic.List[string]

        for ($i = 0; $i -lt $TweakNames.Count; $i++) {
            Assert-TaskNotCancelled

            $toggleName = $TweakNames[$i]
            $tweak = $sync.configs.tweaks.$toggleName
            $isApplied = $false
            Write-TaskProgress "Checking $($tweak.Content)" -Step ($i + 1) -Total $TweakNames.Count

            # Check registry tweaks
            if ($tweak.PSObject.Properties.Name -contains 'registry' -and $tweak.registry) {
                $registryEntries = @($tweak.registry)
                foreach ($regEntry in $registryEntries) {
                    try {
                        if (Test-Path $regEntry.Path) {
                            $regValue = Get-ItemProperty -Path $regEntry.Path -Name $regEntry.Name -ErrorAction SilentlyContinue
                            if ($null -ne $regValue) {
                                $currentValue = $regValue.($regEntry.Name)
                                if ($currentValue -eq $regEntry.Value) {
                                    $isApplied = $true
                                    break
                                }
                            }
                        }
                    } catch {
                        # Skip registry read errors
                    }
                }
            }

            # Check scheduled task tweaks
            if (-not $isApplied -and $tweak.PSObject.Properties.Name -contains 'ScheduledTask' -and $tweak.ScheduledTask) {
                $allTasksMatch = $true
                $matchedTasks = 0
                foreach ($task in $tweak.ScheduledTask) {
                    try {
                        $taskName = Split-Path -Path $task.Name -Leaf
                        $taskFolder = Split-Path -Path $task.Name -Parent
                        if ([string]::IsNullOrWhiteSpace($taskFolder)) {
                            $taskPath = "\"
                        } else {
                            $taskPath = "\" + $taskFolder.Trim("\") + "\"
                        }

                        $scheduledTask = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue
                        # Tasks differ between Windows builds, skip the ones that are not present
                        if (-not $scheduledTask) {
                            continue
                        }

                        $matchedTasks++
                        if ($scheduledTask.State -ne $task.State) {
                            $allTasksMatch = $false
                            break
                        }
                    } catch {
                        $allTasksMatch = $false
                        break
                    }
                }
                if ($allTasksMatch -and $matchedTasks -gt 0) {
                    $isApplied = $true
                }
            }

            # Check service tweaks
            if (-not $isApplied -and $tweak.PSObject.Properties.Name -contains 'service' -and $tweak.service) {
                $allServicesMatch = $true
                foreach ($service in $tweak.service) {
                    try {
                        $svc = Get-Service -Name $service.Name -ErrorAction SilentlyContinue
                        if ($svc -and $svc.StartType -ne $service.StartupType) {
                            $allServicesMatch = $false
                            break
                        }
                    } catch {
                        $allServicesMatch = $false
                        break
                    }
                }
                if ($allServicesMatch) {
                    $isApplied = $true
                }
            }

            if ($isApplied) {
                $appliedTweaks.Add($toggleName)
            }
        }

        [PSCustomObject]@{ AppliedTweaks = $appliedTweaks.ToArray() }
    } -OnComplete {
        param($Task)

        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }

        $appliedTweaks = @($Task.Result.AppliedTweaks)
        $checkedCount = 0
        $skippedCount = $Task.State.SkippedCount

        # Update checkbox state
        foreach ($toggleName in $Task.State.CheckBoxes.Keys) {
            $isApplied = $appliedTweaks -contains $toggleName
            $Task.State.CheckBoxes[$toggleName].IsChecked = $isApplied
            if ($isApplied) {
                # Write-Host "Checked: $toggleName" -ForegroundColor Green
                $checkedCount++
            } else {
                $skippedCount++
            }
        }

        Write-Host "$checkedCount installed tweaks loaded, $skippedCount skipped." -ForegroundColor Cyan
        Invoke-MessageBox -msg "tweak"
    }
}
