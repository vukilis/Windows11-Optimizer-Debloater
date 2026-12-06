function Get-BackgroundTaskContext {
    <#
    .SYNOPSIS
        Returns the state of the background task the caller runs in, or $null outside a task.

    .DESCRIPTION
        Helpers use it to tell whether they run in the background runspace (Write-TaskProgress,
        Assert-TaskNotCancelled, Show-TaskStatusNotice) or on the UI thread / in headless mode.
    #>

    Get-Variable -Name BackgroundTaskContext -Scope Global -ValueOnly -ErrorAction Ignore
}
