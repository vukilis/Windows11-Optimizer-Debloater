function Show-TaskStatusNotice {
    <#
    .SYNOPSIS
        Shows a short message in the status bar at the bottom of the window, then hides it. UI thread only.

    .DESCRIPTION
        For feedback that does not come from a background task, such as a selection that is missing
        or a config file that could not be read. The app shows no message boxes, so this is how a
        handler that runs on the UI thread tells the user what happened.

        Nothing is shown while a task is running, because the status bar then shows that task, nor
        inside a task or in headless mode. Write the message to the console as well.

    .PARAMETER Text
        The message.

    .PARAMETER Mode
        Completed (shown for 5 seconds), Warning or Failed (shown for 12 seconds).

    .PARAMETER Seconds
        Optional. How long to show it instead, for a longer text.

    .EXAMPLE
        Show-TaskStatusNotice -Mode Warning -Text "Select the APPX packages to remove first."
    #>
    param (
        [Parameter(Mandatory)]
        [string]$Text,

        [ValidateSet("Completed", "Warning", "Failed")]
        [string]$Mode = "Completed",

        [int]$Seconds = 0
    )

    if ($script:HeadlessMode -or (Get-BackgroundTaskContext) -or $script:BackgroundTask -or -not $script:BackgroundTaskTimer) { return }

    Set-TaskStatusPanel -Mode $Mode -Percent 100 -Text $Text
    if ($Seconds -le 0) { $Seconds = if ($Mode -eq "Completed") { 5 } else { 12 } }
    # Update-BackgroundTaskStatus hides the notice at this time, then stops the timer
    $script:TaskPanelHideAt = [DateTime]::Now.AddSeconds($Seconds)
    $script:BackgroundTaskTimer.Start()
}
