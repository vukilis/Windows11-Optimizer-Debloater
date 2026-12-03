function Start-BackgroundTask {
    <#
    .SYNOPSIS
        Runs slow work in the background runspace so the window stays responsive.

    .DESCRIPTION
        Only one task runs at a time. While it runs, the status bar at the bottom of the window shows
        its progress and a Cancel button. If another task is still running, the user is told so and
        the new task is not started.

        The script block runs on another thread, in another runspace. Rules:
          - Do NOT touch WPF controls ($psform, $wpf_*, $script:DynamicAppCheckBoxes, ...). Read what
            you need from the controls first and pass it in -ArgumentList.
          - Variables of the caller are NOT visible. Everything comes from -ArgumentList (splatted onto
            the script block's param() block) or from the shared variables listed in
            Initialize-BackgroundTasks ($sync, $programs, $appx, $branch).
          - Every function of this script is available.
          - Report progress with Write-TaskProgress and call Assert-TaskNotCancelled between steps.
          - Invoke-MessageBox works: the dialog is shown on the UI thread when the task ends.
          - Errors behave as on the UI thread ($ErrorActionPreference = 'SilentlyContinue' and
            StrictMode Latest): a failing statement is skipped and the task carries on.

        In headless mode (-Config), or when called from inside a task, the script block runs inline.

    .PARAMETER Name
        Short description, shown in the status bar and the console. Example: "Install applications".

    .PARAMETER ScriptBlock
        The work to run.

    .PARAMETER ArgumentList
        Named arguments for the script block's param() block. Pass plain data only (strings, numbers,
        arrays, PSCustomObjects), never WPF controls.

    .PARAMETER OnComplete
        Optional. Runs on the UI thread when the task has ended, with one argument: an object with
        Name, Status (Completed, Cancelled or Failed), Result (the last object the task output),
        Output (all output), Error, Warnings (count), Duration and State. Update controls here.

    .PARAMETER State
        Optional. UI-side data for OnComplete, for example controls. It is not passed to the worker.

    .OUTPUTS
        $true when the task was started (or ran inline), $false when another task is still running.

    .EXAMPLE
        Start-BackgroundTask -Name "Reset Windows Update" -ScriptBlock { Invoke-FixesUpdate }

    .EXAMPLE
        Start-BackgroundTask -Name "Apply DNS" -ArgumentList @{ Provider = "Google" } -ScriptBlock {
            param($Provider)
            Invoke-ApplyDNS -Provider $Provider
        }
    #>
    param (
        [Parameter(Mandatory)]
        [string]$Name,

        [Parameter(Mandatory)]
        [scriptblock]$ScriptBlock,

        [hashtable]$ArgumentList = @{},

        [scriptblock]$OnComplete,

        $State
    )

    # Inline: already inside a task, headless mode, or no GUI task host (Initialize-BackgroundTasks)
    if ((Get-BackgroundTaskContext) -or $script:HeadlessMode -or -not $script:BackgroundTaskPool) {
        $startedAt = [DateTime]::Now
        $output = @(& $ScriptBlock @ArgumentList)
        if ($OnComplete) {
            $result = [PSCustomObject]@{
                Name     = $Name
                Status   = "Completed"
                Result   = if ($output.Count -gt 0) { $output[-1] } else { $null }
                Output   = $output
                Error    = $null
                Warnings = 0
                Duration = [DateTime]::Now - $startedAt
                State    = $State
            }
            $null = & $OnComplete $result
        }
        return $true
    }

    $running = $script:BackgroundTask
    if ($running -and $running.Handle.IsCompleted -and -not $script:BackgroundTaskTickActive) {
        # It has finished, but the status timer has not collected it yet
        Complete-BackgroundTask
        $running = $script:BackgroundTask
    }
    if ($running) {
        $runningName = $running.Context.Name
        # Write-Host, not Write-Warning: the runspaces share the console host, so a warning written
        # now would also be counted as a warning of the running task
        Write-Host "'$Name' was not started: '$runningName' is still running." -ForegroundColor Yellow
        $null = Invoke-MessageBox -msg "taskBusy" -Text "'$runningName' is still running.`n`nWait until it has finished, or cancel it in the status bar at the bottom of the window. Then start '$Name' again."
        return $false
    }

    $pool = $script:BackgroundTaskPool
    if ($pool.RunspacePoolStateInfo.State -eq [System.Management.Automation.Runspaces.RunspacePoolState]::Opening) {
        # First task right after start-up: wait until the pool has finished opening
        try {
            $pool.EndOpen($script:BackgroundTaskPoolOpening)
        } catch {
            Write-Warning "The background runspace could not be opened: $($_.Exception.Message)"
        }
    }
    if ($pool.RunspacePoolStateInfo.State -ne [System.Management.Automation.Runspaces.RunspacePoolState]::Opened) {
        Write-Warning "The background runspace is not available ($($pool.RunspacePoolStateInfo.State)). '$Name' runs on the UI thread, so the window does not respond until it has finished."
        $script:BackgroundTaskPool = $null
        return (Start-BackgroundTask @PSBoundParameters)
    }

    $powershell = [powershell]::Create()
    $powershell.RunspacePool = $pool

    # State shared with the worker. Only plain values, so both threads can use it safely.
    $context = [hashtable]::Synchronized(@{
        Name            = $Name
        Status          = "Running"
        Message         = ""
        Percent         = -1
        CancelRequested = $false
        PowerShell      = $powershell
        Dialogs         = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
    })

    # A script block belongs to the runspace that created it, so the worker gets its text and
    # recreates it (see Invoke-BackgroundTaskRunner)
    $null = $powershell.AddCommand("Invoke-BackgroundTaskRunner")
    $null = $powershell.AddParameter("Context", $context)
    $null = $powershell.AddParameter("TaskScript", $ScriptBlock.ToString())
    $null = $powershell.AddParameter("Arguments", $ArgumentList)

    $handle = $powershell.BeginInvoke()
    $script:BackgroundTask = @{
        Context      = $context
        PowerShell   = $powershell
        Handle       = $handle
        OnComplete   = $OnComplete
        State        = $State
        StartedAt    = [DateTime]::Now
        Shown        = $false
        ForceStopped = $false
    }

    Write-Host "[Task] Started: $Name" -ForegroundColor DarkCyan
    $script:TaskPanelHideAt = $null
    $script:BackgroundTaskTimer.Start()
    return $true
}
