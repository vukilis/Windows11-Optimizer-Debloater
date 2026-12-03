function Assert-TaskNotCancelled {
    <#
    .SYNOPSIS
        Ends the current background task here if the user pressed Cancel.

    .DESCRIPTION
        Call it between the steps of a background task (before each app, each tweak, ...), where
        stopping leaves nothing half done. Outside a background task it does nothing.

        The task is ended by stopping its own pipeline. Unlike throw, a stop is not swallowed by
        $ErrorActionPreference = 'SilentlyContinue' or by a catch block in the task code. Unlike
        exit, it does not ask the PowerShell console to close.
    #>

    $context = Get-BackgroundTaskContext
    if (-not $context -or -not $context.CancelRequested) { return }

    Write-Host "'$($context.Name)' cancelled." -ForegroundColor Yellow
    $null = $context.PowerShell.BeginStop($null, $null)

    # The stop takes effect at the next statement; wait here so no further step starts
    for ($i = 0; $i -lt 200; $i++) {
        [System.Threading.Thread]::Sleep(50)
    }
    Write-Warning "'$($context.Name)' could not be stopped and continues."
}
