function Close-BackgroundTasks {
    <#
    .SYNOPSIS
        Shuts the background runspace down after the window has closed.

    .DESCRIPTION
        Stops a task that is still running (the Closing handler already asked the user), waits up to
        5 seconds for it, then disposes the runspace pool. If the task does not stop in time, the pool
        is left alone rather than blocking the console.
    #>

    if ($script:BackgroundTaskTimer) {
        $script:BackgroundTaskTimer.Stop()
    }

    $task = $script:BackgroundTask
    if ($task) {
        if (-not $task.Handle.IsCompleted) {
            Stop-BackgroundTask -Force
            if (-not $task.Handle.AsyncWaitHandle.WaitOne(5000)) {
                Write-Warning "'$($task.Context.Name)' did not stop within 5 seconds and is left to finish in the background."
                return
            }
        }
        $task.PowerShell.Dispose()
        $script:BackgroundTask = $null
    }

    $pool = $script:BackgroundTaskPool
    if ($pool) {
        $script:BackgroundTaskPool = $null
        try {
            if ($pool.RunspacePoolStateInfo.State -eq [System.Management.Automation.Runspaces.RunspacePoolState]::Opening) {
                $pool.EndOpen($script:BackgroundTaskPoolOpening)
            }
            $pool.Dispose()
        } catch {
            Write-Warning "Could not close the background runspace: $($_.Exception.Message)"
        }
    }
}
