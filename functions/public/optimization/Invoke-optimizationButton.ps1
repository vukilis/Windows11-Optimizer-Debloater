function Invoke-OptimizationButton {
    <#
    .SYNOPSIS
        Applies all selected CheckBox tweaks dynamically and resets their state.

    .DESCRIPTION
        Which tweaks to apply is read from the checkboxes on the UI thread. The tweaks are applied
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
            "InvokeScript" {
                $apply = $true
            }
        }

        if ($apply) {
            $selectedTweaks.Add($toggleName)
        }
    }

    Start-BackgroundTask -Name "Apply tweaks" -ArgumentList @{ TweakNames = $selectedTweaks.ToArray() } -ScriptBlock {
        param($TweakNames)

        # Save the values these tweaks are about to change, for Restore
        Write-TaskProgress "Saving a snapshot"
        Save-TweakSnapshot -TweakNames $TweakNames -Action "Run tweaks" | Out-Null

        for ($i = 0; $i -lt $TweakNames.Count; $i++) {
            Assert-TaskNotCancelled

            $toggleName = $TweakNames[$i]
            $tweak = $sync.configs.tweaks.$toggleName
            Write-TaskProgress "Applying $($tweak.Content)" -Step ($i + 1) -Total $TweakNames.Count

            if ($tweak.PSObject.Properties.Name -contains 'ScheduledTask' -and $tweak.ScheduledTask) {
                foreach ($msg in "DisableMessage","EnableMessage") {
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "ScheduledTask:" $tweak.$msg -ForegroundColor Yellow }
                }
                foreach ($task in $tweak.ScheduledTask) {
                    try {
                        Set-ScheduledTaskState -Name $task.Name -State $task.State
                    } catch {
                        Write-Warning "Failed to set scheduled task '$($task.Name)' to $($task.State): $_"
                    }
                }
            }

            if ($tweak.PSObject.Properties.Name -contains 'registry' -and $tweak.registry) {
                foreach ($msg in "DisableMessage","EnableMessage") {
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "Registry:" $tweak.$msg -ForegroundColor Green }
                }
                foreach ($regEntry in $tweak.registry) {
                    try {
                        Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $regEntry.Value }
                    catch {
                        Write-Warning "Failed to apply registry tweak: $_" }
                }
            }
            if ($tweak.PSObject.Properties.Name -contains 'InvokeScript' -and $tweak.InvokeScript) {
                foreach ($msg in "DisableMessage","EnableMessage") {
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "InvokeScript:" $tweak.$msg -ForegroundColor Cyan }
                }
                foreach ($script in $tweak.InvokeScript) {
                    Invoke-Scripts -Name $tweak.Content -Script $script
                }
            }
            if ($tweak.PSObject.Properties.Name -contains 'service' -and $tweak.service) {
                foreach ($msg in "DisableMessage","EnableMessage") {
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "Service:" $tweak.$msg -ForegroundColor Magenta }
                }
                foreach ($service in $tweak.service) {
                    try {
                        Set-WinService -Name $service.Name -StartupType $service.StartupType
                    } catch {
                        Write-Warning "Failed to set service '$($service.Name)' to $($service.StartupType): $_"
                    }
                }
            }

            # A tweak with "RequiresRestart": true shows the "Restart needed" notice
            Request-Restart -TweakNames @($toggleName)
        }
    }
}
