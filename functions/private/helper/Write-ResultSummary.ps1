function Write-ResultSummary {
    <#
    .SYNOPSIS
        Writes the summary of an install, uninstall or debloat run to the console, with each failed item and its reason.

    .DESCRIPTION
        Safe to call in a background task. In headless mode (-Config, -Preset) this is the only report.

    .PARAMETER Results
        Objects with Name, Outcome (Done, Unchanged or Failed) and Reason.

    .PARAMETER Action
        Installing, Uninstalling, Upgrading or Removing.

    .EXAMPLE
        Write-ResultSummary -Results $results -Action Installing
    #>
    param(
        [object[]]$Results = @(),
        [Parameter(Mandatory)][string]$Action
    )

    $failed = @($Results | Where-Object { $_ -and $_.Outcome -eq "Failed" })
    $color = if ($failed.Count -gt 0) { "Yellow" } else { "Green" }
    Write-Host "Apps: $(Format-ResultSummary -Results $Results -Action $Action)" -ForegroundColor $color
    foreach ($item in $failed) {
        Write-Host "  Failed: $($item.Name) - $($item.Reason)" -ForegroundColor Yellow
    }
}
