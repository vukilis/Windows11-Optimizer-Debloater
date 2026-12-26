function Invoke-BootHistory {
    <#
    .SYNOPSIS
        The Load boot times button of the Boot time history card on the INFO tab.

    .DESCRIPTION
        Reads the last 20 full boots (Get-BootHistory) in a background task, then shows them on the card
        (Update-BootHistoryView). It loads only on the button, like the Reliability history card. The button then
        reads Refresh, and the Hide button in the card header shows.

    .EXAMPLE
        Invoke-BootHistory
    #>

    Start-BackgroundTask -Name "Boot time history" -ScriptBlock {
        Write-TaskProgress "Reading the boot times"
        Get-BootHistory -Count 20
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Update-BootHistoryView -History $Task.Result
        Switch-CardList -List $wpf_BootHistoryList -Button $wpf_BootHistoryHide -Reset
        $wpf_BootHistoryRefresh.Content = "Refresh"
    } | Out-Null
}
