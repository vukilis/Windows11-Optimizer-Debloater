function Stop-BackgroundTask {
    <#
    .SYNOPSIS
        Cancels the running background task.

    .DESCRIPTION
        The first call asks the task to stop at its next safe point (between two apps, two tweaks,
        ...), so no step is left half done. The Cancel button then reads "Stop now". A second call,
        or -Force, stops the task right away. Programs the task already started (an installer, for
        example) keep running until they finish on their own.

    .PARAMETER Force
        Stop right away instead of after the current step. Used when the window closes.
    #>
    param (
        [switch]$Force
    )

    $task = $script:BackgroundTask
    if (-not $task -or $task.Handle.IsCompleted) { return }

    $context = $task.Context
    if (-not $context.CancelRequested) {
        $context.CancelRequested = $true
        Write-Host "Cancelling '$($context.Name)': it stops after the current step." -ForegroundColor Yellow
    } else {
        # Cancel pressed a second time
        $Force = $true
    }

    if ($Force -and -not $task.ForceStopped) {
        $task.ForceStopped = $true
        Write-Host "Stopping '$($context.Name)' now." -ForegroundColor Yellow
        try {
            $null = $task.PowerShell.BeginStop($null, $null)
        } catch {
            Write-Warning "Could not stop '$($context.Name)': $($_.Exception.Message)"
        }
    }

    $task.Shown = $true
    Update-BackgroundTaskStatus
}
