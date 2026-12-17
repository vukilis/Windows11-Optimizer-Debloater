function Invoke-FeatureInstall {
    <#
    .SYNOPSIS
        Applies all selected CheckBox feature dynamically and resets their state.

    .DESCRIPTION
        Which features to install is read from the checkboxes on the UI thread. The features are
        installed in the background runspace, one after the other.
    #>

    # Read the checkboxes on the UI thread; the background task only gets the feature names
    $selectedFeatures = New-Object System.Collections.Generic.List[string]
    foreach ($featureName in $sync.configs.feature.PSObject.Properties.Name) {
        $tweak = $sync.configs.feature.$featureName
        $apply = $false

        switch ($tweak.Type) {
            "CheckBox" {
                if ($global:FeatureControls.ContainsKey($featureName)) {
                    $apply = [bool]$global:FeatureControls[$featureName].IsChecked
                } elseif ($tweak.DefaultState) {
                    $apply = [bool]$tweak.DefaultState
                }
            }
        }

        if ($apply) {
            $selectedFeatures.Add($featureName)
        }
    }

    Start-BackgroundTask -Name "Install Windows features" -ArgumentList @{ FeatureNames = $selectedFeatures.ToArray() } -ScriptBlock {
        param($FeatureNames)

        for ($i = 0; $i -lt $FeatureNames.Count; $i++) {
            Assert-TaskNotCancelled

            $tweak = $sync.configs.feature.($FeatureNames[$i])
            Write-TaskProgress "Installing $($tweak.Content)" -Step ($i + 1) -Total $FeatureNames.Count

            if ($tweak.PSObject.Properties.Name -contains 'registry' -and $tweak.registry) {
                Write-Host "Applying feature: $($tweak.Content)" -ForegroundColor Green
                foreach ($msg in "DisableMessage","EnableMessage") {
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "InvokeScript:" $tweak.$msg -ForegroundColor Green }
                }
                foreach ($regEntry in $tweak.registry) {
                    try {
                        Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $regEntry.Value
                    }
                    catch {
                        Write-Warning "Failed to apply registry tweak: $_"
                    }
                }
            }

            if ($tweak.PSObject.Properties.Name -contains 'InvokeScript' -and $tweak.InvokeScript) {
                foreach ($msg in "DisableMessage","EnableMessage") {
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "InvokeScript:" $tweak.$msg -ForegroundColor Cyan }
                }
                foreach ($script in $tweak.InvokeScript) {
                    Invoke-Scripts -Name $tweak.Content -Script $script
                    Write-Host "Please Reboot before using." -ForegroundColor Red
                    Request-Restart -Reason "Windows features"
                }
            }

            if ($tweak.PSObject.Properties.Name -contains 'feature' -and $tweak.feature) {
                foreach ($msg in "DisableMessage","EnableMessage") {
                    Write-Host "Applying feature: $($tweak.Content)" -ForegroundColor Green
                    if ($tweak.PSObject.Properties.Name -contains $msg -and $tweak.$msg) { Write-Host "InvokeScript:" $tweak.$msg -ForegroundColor Green }
                }
                foreach ($ft in $tweak.feature) {
                    try {
                        Enable-WindowsOptionalFeature -Online -FeatureName $ft -All -NoRestart
                        Write-Host "Please Reboot before using." -ForegroundColor Red
                        Request-Restart -Reason "Windows features"
                    } catch {
                        Write-Warning "Unable to Install $ft due to unhandled exception"
                        Write-Warning $_.Exception.StackTrace
                    }
                }
            }
        }
    }
}
