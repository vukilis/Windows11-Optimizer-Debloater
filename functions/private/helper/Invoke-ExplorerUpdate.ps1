function Invoke-ExplorerUpdate {
    <#
    .SYNOPSIS
        Restarts Windows Explorer so that shell settings take effect.
    .DESCRIPTION
        Stops Explorer in the current session and waits until it has exited. Winlogon usually starts
        the shell again on its own (AutoRestartShell). If no Explorer runs after a few seconds, starts
        it as the signed-in user without elevation, through a one-time scheduled task, and falls back
        to Start-Process when that fails.

        Do not start explorer.exe right after killing it: the new process finds the old shell that is
        still exiting, hands over to it and quits, which leaves the desktop without a taskbar on
        systems where Winlogon does not restart the shell.
    .PARAMETER action
        Only "restart" is supported.
    .EXAMPLE
        Invoke-ExplorerUpdate
    #>

    param (
        [string]$action = "restart"
    )

    if ($action -ne "restart") { return }

    $explorerPath = Join-Path $env:WINDIR "explorer.exe"
    $sessionId = (Get-Process -Id $PID).SessionId

    # Only this session: as administrator, "taskkill /IM explorer.exe" also killed the shells of other signed-in users.
    # Returns a bool: a script block unrolls an array it outputs, and StrictMode throws on .Count of $null
    # or of a single process.
    $explorerRunning = { [bool](Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sessionId }) }

    $oldExplorer = @(Get-Process -Name explorer -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sessionId })
    $oldExplorer | Stop-Process -Force -ErrorAction SilentlyContinue
    foreach ($process in $oldExplorer) {
        $null = $process.WaitForExit(10000)
    }

    # Give Winlogon the chance to restart the shell, so that two new shells do not race
    $deadline = (Get-Date).AddSeconds(5)
    while (-not (& $explorerRunning) -and (Get-Date) -lt $deadline) {
        [System.Threading.Thread]::Sleep(250)
    }
    if (& $explorerRunning) { return }

    Write-Host "Explorer did not restart on its own, starting it..." -ForegroundColor Yellow

    # This script runs elevated. An elevated shell would launch every app elevated, and Windows refuses
    # to open Store apps from it, so start Explorer with the user's normal token through Task Scheduler.
    # Deleting the task afterwards does not stop the Explorer it started.
    $taskName = "win11deb Explorer restart"
    $started = $false
    try {
        $taskAction = New-ScheduledTaskAction -Execute $explorerPath -ErrorAction Stop
        $taskPrincipal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited -ErrorAction Stop
        # Priority 4 is normal priority (the default 7 is below normal); no time limit, also on battery
        $taskSettings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -Priority 4 -ErrorAction Stop
        Register-ScheduledTask -TaskName $taskName -Action $taskAction -Principal $taskPrincipal -Settings $taskSettings -Force -ErrorAction Stop | Out-Null
        Start-ScheduledTask -TaskName $taskName -ErrorAction Stop

        $deadline = (Get-Date).AddSeconds(10)
        while (-not (& $explorerRunning) -and (Get-Date) -lt $deadline) {
            [System.Threading.Thread]::Sleep(250)
        }
        $started = & $explorerRunning
    } catch {
        Write-Warning "Could not start Explorer as the signed-in user: $_"
    }
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue

    if (-not $started) {
        Start-Process -FilePath $explorerPath
    }
}
