function Invoke-ApplyPreset {
    <#
    .SYNOPSIS
        Applies an OPTIMIZATION preset without launching the GUI (headless -Preset).
    .DESCRIPTION
        Builds a configuration object from the preset's list in preset.json (fastPresetButton, megaPresetButton,
        ultraPresetButton or laptopPresetButton): one tweaks entry per listed tweak, set to $true, in the list's order. Invoke-ApplyConfig
        then applies it as it applies a config file, with the same tweak snapshot and restart notice.
        It creates a restore point first (Set-RestorePoint), and carries on without one when that fails.
    .PARAMETER Preset
        Fast, Mega, Ultra or Laptop.
    .EXAMPLE
        Invoke-ApplyPreset -Preset Fast
    #>
    param(
        [Parameter(Mandatory=$true)]
        [ValidateSet('Fast', 'Mega', 'Ultra', 'Laptop')]
        [string]$Preset
    )

    $presetKey = switch ($Preset) {
        'Fast'  { 'fastPresetButton' }
        'Mega'  { 'megaPresetButton' }
        'Ultra' { 'ultraPresetButton' }
        'Laptop' { 'laptopPresetButton' }
    }
    $presetName = switch ($Preset) {
        'Fast'  { 'Fast' }
        'Mega'  { 'Mega' }
        'Ultra' { 'Ultra' }
        'Laptop' { 'Laptop' }
    }

    if (-not ($sync.configs.preset.PSObject.Properties.Name -contains $presetKey)) {
        Write-Error "Preset $presetName ($presetKey) is not in preset.json."
        return $false
    }

    $tweakSelection = [ordered]@{}
    foreach ($tweakName in @($sync.configs.preset.$presetKey)) {
        $tweakSelection[$tweakName] = $true
    }
    if ($tweakSelection.Count -eq 0) {
        Write-Error "Preset $presetName lists no tweaks."
        return $false
    }

    Write-Host "Creating a restore point..." -ForegroundColor Yellow
    Set-RestorePoint | Out-Null

    $configObject = [PSCustomObject]@{ tweaks = [PSCustomObject]$tweakSelection }
    return (Invoke-ApplyConfig -Config $configObject -Source "Preset $presetName")
}
