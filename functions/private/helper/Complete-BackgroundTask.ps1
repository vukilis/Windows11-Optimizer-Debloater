function Complete-BackgroundTask {
    <#
    .SYNOPSIS
        Collects the background task that has ended (UI thread): reports its outcome in the status
        bar and the console, and runs its OnComplete script block.
    #>

    $task = $script:BackgroundTask
    if (-not $task) { return }

    $context = $task.Context
    $powershell = $task.PowerShell

    $output = @()
    $failure = $null
    try {
        $output = @($powershell.EndInvoke($task.Handle))
    } catch {
        # A cancelled task ends with PipelineStoppedException; anything else is a real failure
        $failure = $_.Exception
        if ($failure.InnerException) { $failure = $failure.InnerException }
    }

    if ($context.Status -eq "Completed") {
        $status = "Completed"
    } elseif ($context.CancelRequested) {
        $status = "Cancelled"
    } else {
        $status = "Failed"
    }

    $errorText = $null
    if ($status -eq "Failed") {
        if ($failure) {
            $errorText = $failure.Message
        } elseif ($powershell.InvocationStateInfo.Reason) {
            $errorText = $powershell.InvocationStateInfo.Reason.Message
        } else {
            $errorText = "The task ended unexpectedly."
        }
    }

    # Count first: the runspaces share the console host, so the Write-Warning calls below could
    # otherwise end up in this task's warning stream as well
    $warningCount = $powershell.Streams.Warning.Count + $powershell.Streams.Error.Count

    # Warnings were already printed by the console host. Errors were not: print them now.
    foreach ($record in @($powershell.Streams.Error)) {
        Write-Warning "[$($context.Name)] $record"
    }

    $powershell.Dispose()
    $script:BackgroundTask = $null

    # Whether the task left Windows waiting for a restart: Set-TaskStatusPanel then keeps the
    # "Restart needed" notice where it would hide the status bar
    Update-RestartNotice

    $duration = [DateTime]::Now - $task.StartedAt
    $time = '{0:00}:{1:00}' -f [math]::Floor($duration.TotalMinutes), $duration.Seconds

    switch ($status) {
        "Completed" {
            if ($warningCount -gt 0) {
                $text = "$($context.Name): finished in $time with $warningCount warning(s), see the console"
                $mode = "Warning"
                Write-Host "[Task] Finished with $warningCount warning(s): $($context.Name) ($time)" -ForegroundColor Yellow
            } else {
                $text = "$($context.Name): finished in $time"
                $mode = "Completed"
                Write-Host "[Task] Finished: $($context.Name) ($time)" -ForegroundColor DarkCyan
            }
        }
        "Cancelled" {
            $text = "$($context.Name): cancelled after $time"
            $mode = "Warning"
            Write-Host "[Task] Cancelled: $($context.Name) ($time)" -ForegroundColor Yellow
        }
        "Failed" {
            $text = "$($context.Name): failed - $errorText"
            $mode = "Failed"
            Write-Warning "[Task] Failed: $($context.Name) ($time): $errorText"
        }
    }

    # What Write-TaskWarning recorded: the user must see it without opening the console, so it stays longer
    $notices = @($context.Notices)
    if ($notices.Count -gt 0) {
        if ($status -eq "Completed") {
            $text = "$($context.Name): finished in $time. $($notices -join ' ')"
            $mode = "Warning"
        } else {
            $text = "$text. $($notices -join ' ')"
        }
    }

    # Quick tasks that went well leave no trace in the status bar
    if ($task.Shown -or $mode -ne "Completed") {
        Set-TaskStatusPanel -Mode $mode -Percent 100 -Text $text
        $seconds = if ($notices.Count -gt 0) { 30 } elseif ($mode -eq "Completed") { 5 } else { 12 }
        $script:TaskPanelHideAt = [DateTime]::Now.AddSeconds($seconds)
    } else {
        Set-TaskStatusPanel -Mode Hidden
    }

    if ($task.OnComplete) {
        $result = [PSCustomObject]@{
            Name     = $context.Name
            Status   = $status
            Result   = if ($output.Count -gt 0) { $output[-1] } else { $null }
            Output   = $output
            Error    = $errorText
            Warnings = $warningCount
            Notices  = $notices
            Duration = $duration
            State    = $task.State
        }
        $null = & $task.OnComplete $result
    }
}
