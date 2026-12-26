function Invoke-RestartWindows {
    <#
    .SYNOPSIS
        Restarts Windows with shutdown.exe /r /t 0. Returns nothing, or the exit code when that fails.

    .DESCRIPTION
        Without /f, Windows asks the open apps to close first, so an app with unsaved work can still stop the restart.
        Used by the Restart Computer tweak (DblRestartPC) and by the "Restart needed" notice. Safe to call in a
        background task.

    .EXAMPLE
        Invoke-RestartWindows
    #>

    Write-Host "Restarting Windows..." -ForegroundColor Yellow
    $shutdown = Join-Path $env:SystemRoot "System32\shutdown.exe"
    & $shutdown /r /t 0 | Out-Null
    $exitCode = $LASTEXITCODE
    if ($exitCode -ne 0) {
        Write-Warning "shutdown.exe could not restart Windows (exit code $exitCode). Restart it from the Start menu."
        return $exitCode
    }
}
