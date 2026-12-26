function Invoke-OptimizationUndo {
    <#
    .SYNOPSIS
        Undo all selected CheckBox tweaks dynamically and resets their state.

    .DESCRIPTION
        Which tweaks to undo is read from the checkboxes on the UI thread. The tweaks are reverted
        in the background runspace, one after the other.
    #>

    # Read the checkboxes on the UI thread; the background task only gets the tweak names
    $selectedTweaks = New-Object System.Collections.Generic.List[string]
    foreach ($toggleName in $sync.configs.tweaks.PSObject.Properties.Name) {
        $tweak = $sync.configs.tweaks.$toggleName

        $apply = $false

        switch ($tweak.Type) {
            "ScheduledTask" {
                $apply = $true
            }
            "CheckBox" {
                $controlVar = Get-Variable -Name "wpf_$toggleName" -ErrorAction SilentlyContinue
                if ($controlVar) {
                    $apply = [bool]$controlVar.Value.IsChecked
                } elseif ($tweak.DefaultState) {
                    $apply = [bool]$tweak.DefaultState
                }
            }
            "UndoScript" {
                $apply = $true
            }
        }

        if ($apply) {
            $selectedTweaks.Add($toggleName)
        }
    }

    Start-BackgroundTask -Name "Undo tweaks" -ArgumentList @{ TweakNames = $selectedTweaks.ToArray() } -State $selectedTweaks.ToArray() -ScriptBlock {
        param($TweakNames)

        # Save the values these tweaks are about to change, for Restore
        Write-TaskProgress "Saving a snapshot"
        Save-TweakSnapshot -TweakNames $TweakNames -Action "Undo tweaks" | Out-Null

        for ($i = 0; $i -lt $TweakNames.Count; $i++) {
            Assert-TaskNotCancelled

            $toggleName = $TweakNames[$i]
            $tweak = $sync.configs.tweaks.$toggleName
            Write-TaskProgress "Reverting $($tweak.Content)" -Step ($i + 1) -Total $TweakNames.Count

            if ($tweak.PSObject.Properties.Name -contains 'ScheduledTask' -and $tweak.ScheduledTask) {
                Write-Host "ScheduledTask: Revert the $($tweak.Content) to the default settings!" -ForegroundColor Yellow
                foreach ($task in $tweak.ScheduledTask) {
                    try {
                        Set-ScheduledTaskState -Name $task.Name -State $task.OriginalState
                    } catch {
                        Write-Warning "Failed to set scheduled task '$($task.Name)' to $($task.OriginalState): $_"
                    }
                }
            }

            if ($tweak.PSObject.Properties.Name -contains 'registry' -and $tweak.registry) {
                Write-Host "Registry: Revert the $($tweak.Content) to the default settings!" -ForegroundColor Green
                foreach ($regEntry in $tweak.registry) {
                    try {
                        Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $regEntry.OriginalValue }
                    catch {
                        Write-Warning "Failed to apply registry tweak: $_" }
                }
            }
            if ($tweak.PSObject.Properties.Name -contains 'UndoScript' -and $tweak.UndoScript) {
                Write-Host "UndoScript: Revert the $($tweak.Content) to the default settings!" -ForegroundColor Cyan
                foreach ($script in $tweak.UndoScript) {
                    Invoke-Scripts -Name $tweak.Content -Script $script
                }
            }
            if ($tweak.PSObject.Properties.Name -contains 'service' -and $tweak.service) {
                Write-Host "Service: Revert the $($tweak.Content) to the default settings!" -ForegroundColor Magenta
                foreach ($service in $tweak.service) {
                    try {
                        Set-WinService -Name $service.Name -StartupType $service.OriginalType
                    } catch {
                        Write-Warning "Failed to set service '$($service.Name)' to $($service.OriginalType): $_"
                    }
                }
            }

            # Reverting a tweak with "RequiresRestart": true needs a restart too
            Request-Restart -TweakNames @($toggleName)
        }
    } -OnComplete {
        param($Task)
        # "Partly applied" is no longer known for these tweaks; Detect applied reads them again
        if (@($Task.State).Count -gt 0) { Set-TweakPartialMark -Names @($Task.State) }
        # Some tweaks set the same values as a switch or dropdown
        Update-TweakSwitches
    }
}
