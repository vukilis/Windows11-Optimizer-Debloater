function Update-RestartNotice {
    <#
    .SYNOPSIS
        Collects why Windows needs a restart, after a background task has ended. UI thread only.

    .DESCRIPTION
        Adds to $script:RestartReasons the reasons that tasks recorded with Request-Restart, and every
        pending restart of Get-PendingRestart that is new or changed since the window opened
        (Initialize-RestartNotice). Reasons are only added, never removed: they hold until Windows
        restarts.

        A new reason shows the notice again after Later hid it. Set-TaskStatusPanel shows the notice
        whenever the status bar would otherwise hide.
    #>

    $found = New-Object System.Collections.Generic.List[string]
    foreach ($reason in @($sync.RestartReasons)) { $found.Add([string]$reason) }

    $pending = Get-PendingRestart
    foreach ($name in $pending.Keys) {
        $before = $null
        if ($script:PendingRestartBaseline.ContainsKey($name)) { $before = $script:PendingRestartBaseline[$name] }
        if ($before -ne $pending[$name]) { $found.Add($name) }
    }

    foreach ($reason in $found) {
        if ($script:RestartReasons.Contains($reason)) { continue }
        $script:RestartReasons.Add($reason)
        $script:RestartNoticeDismissed = $false
        if ($pending.ContainsKey($reason)) {
            Write-Host "Restart needed: $reason" -ForegroundColor Yellow
        }
    }
}
