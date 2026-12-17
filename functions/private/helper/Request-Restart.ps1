function Request-Restart {
    <#
    .SYNOPSIS
        Records that a change needs a restart of Windows, so the status bar shows "Restart needed".

    .DESCRIPTION
        Safe to call from a background task: it only adds the reason to $sync.RestartReasons, a
        synchronized list that the UI thread reads when the task has ended (Update-RestartNotice).
        Each reason is kept once.

        With -TweakNames it records every tweak whose tweaks.json entry has "RequiresRestart": true,
        named by its Content. The field is optional.

    .PARAMETER Reason
        What needs the restart, as the status bar names it.

    .PARAMETER TweakNames
        tweaks.json keys of the tweaks that were just applied or reverted.

    .EXAMPLE
        Request-Restart -Reason "Windows features"

    .EXAMPLE
        Request-Restart -TweakNames @("DblIPv6", "DblHiber")
    #>
    param (
        [string]$Reason,

        [string[]]$TweakNames = @()
    )

    $reasons = New-Object System.Collections.Generic.List[string]
    if ($Reason) { $reasons.Add($Reason) }

    foreach ($name in $TweakNames) {
        if (-not $name -or $sync.configs.tweaks.PSObject.Properties.Name -notcontains $name) { continue }
        $tweak = $sync.configs.tweaks.$name
        if ($tweak.PSObject.Properties.Name -contains 'RequiresRestart' -and $tweak.RequiresRestart -eq $true) {
            $reasons.Add([string]$tweak.Content)
        }
    }

    foreach ($item in $reasons) {
        if ($sync.RestartReasons.Contains($item)) { continue }
        $null = $sync.RestartReasons.Add($item)
        Write-Host "Restart needed: $item" -ForegroundColor Yellow
    }
}
