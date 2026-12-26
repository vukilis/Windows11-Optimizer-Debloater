function Show-TaskResults {
    <#
    .SYNOPSIS
        Shows the results of an install, uninstall or debloat task: the summary in the status bar, and the failed items
        in the panel above it. UI thread only, from the task's OnComplete.

    .PARAMETER TaskName
        The name of the task, as the status bar showed it.

    .PARAMETER Action
        Installing, Uninstalling or Removing.

    .PARAMETER Results
        Objects with Name, Outcome (Done, Unchanged or Failed), Reason and Item.

    .PARAMETER Notices
        The task's Notices (Write-TaskWarning), shown after the summary.

    .EXAMPLE
        Show-TaskResults -TaskName "Install applications" -Action Installing -Results $Task.Result.Results
    #>
    param(
        [Parameter(Mandatory)][string]$TaskName,
        [Parameter(Mandatory)][string]$Action,
        [object[]]$Results = @(),
        [string[]]$Notices = @()
    )

    $failed = @($Results | Where-Object { $_ -and $_.Outcome -eq "Failed" })
    $mode = if ($failed.Count -gt 0 -or $Notices.Count -gt 0) { "Warning" } else { "Completed" }

    Update-TaskFailures -Action $Action -Failed $failed
    $text = "$($TaskName): $(Format-ResultSummary -Results $Results -Action $Action)"
    if ($Notices.Count -gt 0) { $text += ". " + ($Notices -join " ") }
    $seconds = if ($Notices.Count -gt 0) { 30 } else { 0 }
    Show-TaskStatusNotice -Mode $mode -Seconds $seconds -Text $text
}
