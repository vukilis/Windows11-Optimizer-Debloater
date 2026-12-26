function Invoke-FeatureEntry {
    <#
    .SYNOPSIS
        Applies one entry of feature.json: its registry values, its scripts and its Windows optional features.

    .DESCRIPTION
        Used by the Install button of the CONFIG tab (Invoke-FeatureInstall) and by -Config (Invoke-ApplyConfig), so both
        do the same. It touches no controls, so it runs in a background task. Each optional feature is turned on
        separately: one that this edition of Windows does not have writes a warning, and the others still run.

    .PARAMETER Name
        The key in feature.json.

    .EXAMPLE
        Invoke-FeatureEntry -Name FeatureSandbox
    #>
    param(
        [Parameter(Mandatory)][string]$Name
    )

    $entry = $sync.configs.feature.$Name
    $fields = @($entry.PSObject.Properties.Name)

    Write-Host "Applying feature: $($entry.Content)" -ForegroundColor Green
    foreach ($field in "DisableMessage", "EnableMessage") {
        if ($fields -contains $field -and $entry.$field) { Write-Host $entry.$field -ForegroundColor Cyan }
    }

    if ($fields -contains 'registry' -and $entry.registry) {
        foreach ($regEntry in $entry.registry) {
            Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $regEntry.Value
        }
    }

    if ($fields -contains 'InvokeScript' -and $entry.InvokeScript) {
        foreach ($script in $entry.InvokeScript) {
            Invoke-Scripts -Name $entry.Content -Script $script | Out-Null
        }
        Request-Restart -Reason "Windows features"
    }

    if ($fields -contains 'feature' -and $entry.feature) {
        foreach ($feature in $entry.feature) {
            Write-Host "Turning on $feature"
            try {
                Enable-WindowsOptionalFeature -Online -FeatureName $feature -All -NoRestart -ErrorAction Stop | Out-Null
                Request-Restart -Reason "Windows features"
            } catch {
                Write-Warning "Could not turn on $($feature): $($_.Exception.Message)"
            }
        }
    }
}
