function Write-TaskProgress {
    <#
    .SYNOPSIS
        Reports the progress of the current background task in the status bar.

    .DESCRIPTION
        Outside a background task (UI thread, headless mode) it does nothing: the console output of
        the task already says what is happening.

    .PARAMETER Status
        What the task is doing now, e.g. "Installing Git".

    .PARAMETER Step
        Number of the current step, starting at 1. Use it together with -Total.

    .PARAMETER Total
        Number of steps. When given, the status shows "(Step of Total)" and the bar a percentage;
        otherwise the bar shows that the task is busy.

    .EXAMPLE
        Write-TaskProgress "Installing $($package.Name)" -Step ($i + 1) -Total $packages.Count
    #>
    param (
        [Parameter(Mandatory, Position = 0)]
        [string]$Status,

        [int]$Step = 0,

        [int]$Total = 0
    )

    $context = Get-BackgroundTaskContext
    if (-not $context) { return }

    if ($Total -gt 0) {
        $context.Message = "$Status ($Step of $Total)"
        $context.Percent = [int][math]::Max(0, [math]::Floor((($Step - 1) / $Total) * 100))
    } else {
        $context.Message = $Status
        $context.Percent = -1
    }
}
