function Invoke-ReliabilityHistory {
    <#
    .SYNOPSIS
        The Load history button of the Reliability history card on the INFO tab.

    .DESCRIPTION
        Reads the last 30 days of app crashes, blue screens and failed updates (Get-ReliabilityHistory) in a background
        task, because the Win32_ReliabilityRecords query takes seconds, then shows them grouped on the card
        (Update-ReliabilityView). The button then reads Refresh, and the Hide button in the card header shows.

    .EXAMPLE
        Invoke-ReliabilityHistory
    #>

    Start-BackgroundTask -Name "Reliability history" -ScriptBlock {
        Get-ReliabilityHistory -Days 30
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Update-ReliabilityView -History $Task.Result
        Switch-CardList -List $wpf_ReliabilityList -Button $wpf_ReliabilityHide -Reset
        $wpf_ReliabilityRefresh.Content = "Refresh"
    } | Out-Null
}
