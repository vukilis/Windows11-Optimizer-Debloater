function Invoke-TweakHistoryButton {
    <#
    .SYNOPSIS
        Opens the Restore flyout of the OPTIMIZATION tab with the saved tweak snapshots, newest first and selected.

    .DESCRIPTION
        Fills TweakHistoryList from Get-TweakSnapshots: one item per snapshot, its file path in Tag. With no snapshot
        the list hides, TweakHistoryEmpty shows and the Restore button is disabled. UI thread only.

    .EXAMPLE
        Invoke-TweakHistoryButton
    #>

    $wpf_TweakHistoryList.Items.Clear()
    foreach ($snapshot in @(Get-TweakSnapshots)) {
        $item = New-Object System.Windows.Controls.ListBoxItem
        $item.Content = $snapshot.Label
        $item.Tag = $snapshot.Path
        $item.ToolTip = "$($snapshot.Changes) saved values`n$($snapshot.Path)"
        [void]$wpf_TweakHistoryList.Items.Add($item)
    }

    $hasSnapshots = $wpf_TweakHistoryList.Items.Count -gt 0
    if ($hasSnapshots) {
        $wpf_TweakHistoryList.SelectedIndex = 0
        $wpf_TweakHistoryList.Visibility = "Visible"
        $wpf_TweakHistoryEmpty.Visibility = "Collapsed"
    } else {
        $wpf_TweakHistoryList.Visibility = "Collapsed"
        $wpf_TweakHistoryEmpty.Visibility = "Visible"
    }
    $wpf_TweakHistoryRestore.IsEnabled = $hasSnapshots

    $wpf_TweakHistoryPopup.IsOpen = $true
}
