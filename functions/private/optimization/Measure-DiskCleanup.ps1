function Measure-DiskCleanup {
    <#
    .SYNOPSIS
        Measures how much space the items of the Disk cleanup card use.

    .DESCRIPTION
        Adds up the files of each item (Get-DiskCleanupTargets, Get-DiskCleanupFolderSize).
        Reports each item in the status bar and checks Cancel between items. Meant to run in a background task.
        An item with no paths (DiskCleanup) is not measured: Bytes is $null and Text says so.
        Returns one object per item: Id, Bytes (an [int64] or $null) and Text (what the
        card shows, e.g. "1.4 GB" or "3 packages").

    .PARAMETER Ids
        The items to measure. Without it, all of them.

    .EXAMPLE
        Measure-DiskCleanup -Ids Temp, RecycleBin
    #>
    param (
        [string[]]$Ids
    )

    $targets = @(Get-DiskCleanupTargets)
    if ($Ids) { $targets = @($targets | Where-Object { $Ids -contains $_.Id }) }

    $results = @()
    for ($i = 0; $i -lt $targets.Count; $i++) {
        $target = $targets[$i]
        Assert-TaskNotCancelled
        Write-TaskProgress "Measuring: $($target.Name)" -Step ($i + 1) -Total $targets.Count

        if (@($target.Paths).Count -eq 0) {
            $results += [PSCustomObject]@{ Id = $target.Id; Bytes = $null; Text = "Not measured" }
            continue
        }

        [int64]$bytes = 0
        foreach ($item in $target.Paths) {
            $filter = if ($item.ContainsKey("Filter")) { $item.Filter } else { $null }
            $bytes += Get-DiskCleanupFolderSize -Path $item.Path -Filter $filter
        }
        Write-Host ("{0}: {1}" -f $target.Name, (Format-ByteSize $bytes))
        $results += [PSCustomObject]@{ Id = $target.Id; Bytes = $bytes; Text = (Format-ByteSize $bytes) }
    }

    $results
}
