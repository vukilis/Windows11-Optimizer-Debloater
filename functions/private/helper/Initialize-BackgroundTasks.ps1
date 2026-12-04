function Initialize-BackgroundTasks {
    <#
    .SYNOPSIS
        Prepares the background runspace, the status-bar timer and the window-closing guard.

    .DESCRIPTION
        Slow work (installs, tweaks, Windows Update changes, ...) runs in a background runspace so
        the WPF window keeps responding. This function:
          1. Builds an InitialSessionState that contains every function defined by this script and
             the shared variables those functions read ($sync, $programs, $appx, $branch, ...).
          2. Opens a single-thread runspace pool asynchronously, so the first task starts quickly.
          3. Creates the DispatcherTimer that runs Update-BackgroundTaskStatus on the UI thread.
          4. Asks for confirmation when the window is closed while a task is still running.

        Call it once, after all function files are loaded and before ShowDialog() (see closure.ps1).
        See Start-BackgroundTask for how to run work in the background.
    #>

    $sessionState = [System.Management.Automation.Runspaces.InitialSessionState]::CreateDefault()

    # Copy the functions defined by this script into the worker. A function that existed before
    # main.ps1 ran ($script:BaselineFunctions) and still has the same script block is left out: a
    # built-in or profile function, or a leftover of an earlier run that this run does not define.
    # A function this run defined again has a new script block, so it is copied.
    foreach ($function in Get-ChildItem -Path Function:) {
        $baselineScriptBlock = $script:BaselineFunctions[$function.Name]
        if ($null -ne $baselineScriptBlock -and [object]::ReferenceEquals($baselineScriptBlock, $function.ScriptBlock)) { continue }
        $entry = [System.Management.Automation.Runspaces.SessionStateFunctionEntry]::new($function.Name, $function.ScriptBlock.ToString())
        $sessionState.Commands.Add($entry)
    }

    # Shared data. $sync is a synchronized hashtable, so the worker sees the very same object.
    # WPF controls ($psform, $wpf_*) are deliberately NOT shared: only the UI thread may touch them.
    $sharedVariables = @{
        sync          = $sync
        programs      = $programs
        appx          = $appx
        branch        = $branch
        ScriptVersion = $ScriptVersion
        HeadlessMode  = $false
    }
    foreach ($name in $sharedVariables.Keys) {
        $entry = [System.Management.Automation.Runspaces.SessionStateVariableEntry]::new($name, $sharedVariables[$name], $null)
        $sessionState.Variables.Add($entry)
    }

    # One worker thread: tasks run one at a time, so two of them never change the system at once.
    # Passing $Host sends Write-Host / Write-Warning output of the tasks to this console and the log.
    $pool = [runspacefactory]::CreateRunspacePool(1, 1, $sessionState, $Host)
    # STA like the UI thread: several tweaks use COM objects (WScript.Shell, Windows Update agent)
    $pool.ApartmentState = [System.Threading.ApartmentState]::STA
    $pool.ThreadOptions = [System.Management.Automation.Runspaces.PSThreadOptions]::ReuseThread
    $script:BackgroundTaskPoolOpening = $pool.BeginOpen($null, $null)
    $script:BackgroundTaskPool = $pool

    # The timer only runs while a task is running or its result is on screen
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(150)
    $timer.Add_Tick({ Update-BackgroundTaskStatus })
    $script:BackgroundTaskTimer = $timer

    $psform.Add_Closing({
        param($sender, $e)

        $task = $script:BackgroundTask
        if (-not $task -or $task.Handle.IsCompleted) { return }

        $answer = [System.Windows.MessageBox]::Show(
            $sender,
            "'$($task.Context.Name)' is still running.`n`nClose the window anyway? The task is stopped at its current step. Programs it already started (an installer, for example) keep running until they finish.",
            "A task is still running",
            [System.Windows.MessageBoxButton]::YesNo,
            [System.Windows.MessageBoxImage]::Warning)

        if ($answer -ne [System.Windows.MessageBoxResult]::Yes) {
            $e.Cancel = $true
            return
        }

        Stop-BackgroundTask -Force
    })
}
