function Invoke-RestartNoticeButton {
    <#
    .SYNOPSIS
        Handles the Restart and Later buttons of the "Restart needed" notice in the status bar.

    .DESCRIPTION
        The app shows no message boxes, so Restart asks for a second click: the first one turns it
        into "Confirm restart", the second restarts Windows with shutdown.exe /r /t 0. Without /f,
        Windows asks the open apps to close, so an app with unsaved work can still stop the restart.

        Later hides the notice until a new reason for a restart comes up.

    .PARAMETER Action
        Restart or Later.

    .EXAMPLE
        Invoke-RestartNoticeButton -Action Restart
    #>
    param (
        [ValidateSet("Restart", "Later")]
        [string]$Action = "Restart"
    )

    if ($Action -eq "Later") {
        $script:RestartArmed = $false
        $script:RestartNoticeDismissed = $true
        Write-Host "Restart postponed. Restart Windows later to finish: $($script:RestartReasons -join ', ')" -ForegroundColor Yellow
        Set-TaskStatusPanel -Mode Hidden
        return
    }

    if ($script:BackgroundTask) {
        Write-Warning "Wait until '$($script:BackgroundTask.Context.Name)' has finished, then restart."
        return
    }

    if (-not $script:RestartArmed) {
        $script:RestartArmed = $true
        Set-TaskStatusPanel -Mode Restart
        return
    }

    $script:RestartArmed = $false
    Write-Host "Restarting Windows..." -ForegroundColor Yellow
    $shutdown = Join-Path $env:SystemRoot "System32\shutdown.exe"
    & $shutdown /r /t 0
    if ($LASTEXITCODE -ne 0) {
        Write-Warning "shutdown.exe could not restart Windows (exit code $LASTEXITCODE). Restart it from the Start menu."
        Show-TaskStatusNotice -Mode Failed -Text "Windows could not be restarted (exit code $LASTEXITCODE). Restart it from the Start menu."
    }
}
