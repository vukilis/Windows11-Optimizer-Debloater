function Invoke-DiskCleanupMeasure {
    <#
    .SYNOPSIS
        The Measure button of the Disk cleanup card: measures every item in a background task and shows the sizes.

    .DESCRIPTION
        Measure-DiskCleanup adds up the folders of each item. The sizes appear when the task ends (Update-DiskCleanupView). Nothing is deleted.

    .EXAMPLE
        Invoke-DiskCleanupMeasure
    #>

    Start-BackgroundTask -Name "Measure disk space" -ScriptBlock {
        [PSCustomObject]@{ Items = @(Measure-DiskCleanup) }
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Update-DiskCleanupView -Items $Task.Result.Items
    } | Out-Null
}
