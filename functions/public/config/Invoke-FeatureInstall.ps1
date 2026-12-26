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
            Invoke-FeatureEntry -Name $FeatureNames[$i]
        }
    }
}
