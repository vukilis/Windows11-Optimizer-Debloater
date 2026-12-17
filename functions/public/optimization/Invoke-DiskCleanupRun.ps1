function Invoke-DiskCleanupRun {
    <#
    .SYNOPSIS
        The Clean selected button of the Disk cleanup card: cleans the ticked items in one background task, then measures them again.

    .DESCRIPTION
        Reads the ticked checkboxes (Clean<Id>) on the UI thread, then cleans each item (Invoke-DiskCleanupItem) with
        progress in the status bar and Cancel between items, and measures the cleaned items again
        (Measure-DiskCleanup). The card then shows the new sizes and how much space was freed.
        With nothing ticked it shows a notice in the status bar.

    .EXAMPLE
        Invoke-DiskCleanupRun
    #>

    $ids = @()
    foreach ($target in @(Get-DiskCleanupTargets)) {
        $checkBox = $psform.FindName("Clean$($target.Id)")
        if ($checkBox -and $checkBox.IsChecked) { $ids += $target.Id }
    }

    if ($ids.Count -eq 0) {
        Write-Warning "Disk cleanup: tick the items to clean first."
        Show-TaskStatusNotice -Mode Warning -Text "Disk cleanup: tick the items to clean first"
        return
    }

    Start-BackgroundTask -Name "Disk cleanup" -ArgumentList @{ Ids = $ids } -ScriptBlock {
        param($Ids)

        $names = @{}
        foreach ($target in @(Get-DiskCleanupTargets)) { $names[$target.Id] = $target.Name }

        for ($i = 0; $i -lt $Ids.Count; $i++) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Cleaning: $($names[$Ids[$i]])" -Step ($i + 1) -Total $Ids.Count
            Invoke-DiskCleanupItem -Id $Ids[$i]
        }

        Write-Host ""
        Write-Host "Measuring the cleaned items again..." -ForegroundColor Yellow
        [PSCustomObject]@{ Ids = $Ids; Items = @(Measure-DiskCleanup -Ids $Ids) }
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }

        # Freed space: only for the items that had been measured before
        [int64]$freed = 0
        $known = $false
        foreach ($item in $Task.Result.Items) {
            if ($null -eq $item.Bytes) { continue }
            if (-not $script:DiskCleanupSizes.ContainsKey($item.Id)) { continue }
            $before = $script:DiskCleanupSizes[$item.Id]
            if ($null -eq $before) { continue }
            $known = $true
            if ($before -gt $item.Bytes) { $freed += ($before - $item.Bytes) }
        }

        $freedText = $null
        if ($known) {
            $freedText = "Freed " + (Format-ByteSize $freed)
            Write-Host "Disk cleanup: $($freedText.ToLower())." -ForegroundColor Green
        }
        Update-DiskCleanupView -Items $Task.Result.Items -Note $freedText
    } | Out-Null
}
