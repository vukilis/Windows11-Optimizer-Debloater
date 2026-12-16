function Initialize-StartupApps {
    <#
    .SYNOPSIS
        Loads the STARTUP tab the first time it is opened.

    .DESCRIPTION
        Reading the scheduled tasks takes a moment, so the list is not read at startup but when the user first
        opens the tab (Tab6BT). If another task was running then, the list loads on the next visit, or with Refresh.
        Call it once from closure.ps1, before ShowDialog(). UI thread only.

    .EXAMPLE
        Initialize-StartupApps
    #>

    if (-not $wpf_Tab6BT -or -not $wpf_StartupList) {
        Write-Warning "The STARTUP tab is not in MainWindow.xaml, so it is not loaded"
        return
    }

    $wpf_Tab6BT.Add_Click({
        if (-not $script:StartupLoaded) { Invoke-StartupRefresh }
    })
}
