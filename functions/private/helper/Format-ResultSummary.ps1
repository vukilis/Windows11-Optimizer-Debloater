function Format-ResultSummary {
    <#
    .SYNOPSIS
        Sums up the results of an install, uninstall or debloat run in one line, such as "8 installed, 2 failed".

    .PARAMETER Results
        Objects with an Outcome: Done, Unchanged or Failed.

    .PARAMETER Action
        Installing, Uninstalling, Upgrading or Removing. Picks the words.

    .EXAMPLE
        Format-ResultSummary -Results $results -Action Installing
    #>
    param(
        [object[]]$Results = @(),

        [Parameter(Mandatory)]
        [ValidateSet("Installing", "Uninstalling", "Upgrading", "Removing")]
        [string]$Action
    )

    $words = @{
        Installing   = @("installed", "already up to date")
        Uninstalling = @("uninstalled", "not installed")
        Upgrading    = @("upgraded", "already up to date")
        Removing     = @("removed", "not installed")
    }

    $done = @($Results | Where-Object { $_ -and $_.Outcome -eq "Done" }).Count
    $unchanged = @($Results | Where-Object { $_ -and $_.Outcome -eq "Unchanged" }).Count
    $failed = @($Results | Where-Object { $_ -and $_.Outcome -eq "Failed" }).Count

    $parts = New-Object System.Collections.Generic.List[string]
    if ($done -gt 0 -or ($unchanged + $failed) -eq 0) { $parts.Add("$done $($words[$Action][0])") }
    if ($unchanged -gt 0) { $parts.Add("$unchanged $($words[$Action][1])") }
    if ($failed -gt 0) { $parts.Add("$failed failed") }
    return ($parts -join ", ")
}
