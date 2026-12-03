function Invoke-BackgroundTaskRunner {
    <#
    .SYNOPSIS
        Entry point of a task inside the background runspace. Use Start-BackgroundTask instead.

    .DESCRIPTION
        Recreates the task script block in this runspace (a script block belongs to the runspace
        that created it) and runs it with the same error settings as the UI thread.

        There is deliberately no try/catch (or try/finally) here. Inside a try block the first
        failing statement would abort the whole task, while the existing handlers rely on
        PowerShell skipping a failing statement and carrying on. Cancellation therefore stops the
        pipeline (see Assert-TaskNotCancelled) instead of throwing.

    .PARAMETER Context
        The synchronized task state created by Start-BackgroundTask.

    .PARAMETER TaskScript
        The text of the task script block.

    .PARAMETER Arguments
        Named arguments, splatted onto the task script block.
    #>
    param (
        $Context,
        [string]$TaskScript,
        [hashtable]$Arguments
    )

    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'SilentlyContinue'

    $global:BackgroundTaskContext = $Context
    $taskBlock = [scriptblock]::Create($TaskScript)
    & $taskBlock @Arguments
    $Context.Status = "Completed"
    $global:BackgroundTaskContext = $null
}
