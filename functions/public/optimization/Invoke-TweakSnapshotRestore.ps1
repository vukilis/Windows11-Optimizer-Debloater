function Invoke-TweakSnapshotRestore {
    <#
    .SYNOPSIS
        Restores the snapshot picked in the Restore flyout of the OPTIMIZATION tab, in a background task.

    .DESCRIPTION
        Reads the picked snapshot on the UI thread, closes the flyout and runs Restore-TweakSnapshot in the
        background. When the task ends, even when cancelled or failed part way, the switches and dropdowns of the
        OPTIMIZATION tab are read again, so they match the system.

    .EXAMPLE
        Invoke-TweakSnapshotRestore
    #>

    $item = $wpf_TweakHistoryList.SelectedItem
    if (-not $item) {
        Write-Warning "Pick a snapshot to restore first."
        Show-TaskStatusNotice -Text "Pick a snapshot to restore first." -Mode Warning
        return
    }
    $path = [string]$item.Tag
    $wpf_TweakHistoryPopup.IsOpen = $false

    Start-BackgroundTask -Name "Restore snapshot" -ArgumentList @{ Path = $path } -ScriptBlock {
        param($Path)
        Restore-TweakSnapshot -Path $Path
    } -OnComplete {
        param($Task)

        # The restore may have changed what the switches and dropdowns show
        Update-TweakSwitches
        Set-TweakPartialMark    # and what Detect applied marked as partly applied
    }
}
