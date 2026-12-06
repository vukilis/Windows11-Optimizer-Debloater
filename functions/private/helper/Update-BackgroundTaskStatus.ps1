function Update-BackgroundTaskStatus {
    <#
    .SYNOPSIS
        Status-bar timer tick (UI thread): shows the progress of the running task and collects it
        once it has ended.
    #>

    # An OnComplete script block run from here (Complete-BackgroundTask) can keep the dispatcher
    # running, for example with a file dialog, so the timer can fire again before this call returns
    if ($script:BackgroundTaskTickActive) { return }
    $script:BackgroundTaskTickActive = $true

    $task = $script:BackgroundTask
    if ($task -and $task.Handle.IsCompleted) {
        Complete-BackgroundTask
    } elseif ($task) {
        $elapsed = [DateTime]::Now - $task.StartedAt

        # Quick tasks (a single registry toggle) end before the bar would just flicker
        if (-not $task.Shown -and $elapsed.TotalMilliseconds -ge 400) {
            $task.Shown = $true
        }

        if ($task.Shown) {
            $context = $task.Context
            $time = '{0:00}:{1:00}' -f [math]::Floor($elapsed.TotalMinutes), $elapsed.Seconds
            if ($context.CancelRequested) {
                Set-TaskStatusPanel -Mode Cancelling -Text "$($context.Name): cancelling, the current step finishes first  [$time]"
            } elseif ($context.Message) {
                Set-TaskStatusPanel -Mode Running -Percent $context.Percent -Text "$($context.Name): $($context.Message)  [$time]"
            } else {
                Set-TaskStatusPanel -Mode Running -Text "$($context.Name)  [$time]"
            }
        }
    } elseif ($script:TaskPanelHideAt -and [DateTime]::Now -ge $script:TaskPanelHideAt) {
        $script:TaskPanelHideAt = $null
        Set-TaskStatusPanel -Mode Hidden
    }

    # Idle and nothing on screen: no need to keep ticking
    if (-not $script:BackgroundTask -and -not $script:TaskPanelHideAt) {
        $script:BackgroundTaskTimer.Stop()
    }

    $script:BackgroundTaskTickActive = $false
}
