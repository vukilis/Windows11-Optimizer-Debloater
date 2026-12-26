function Update-RestoreDebloatView {
    <#
    .SYNOPSIS
        Fills the Restore apps flyout of the DEBLOAT tab with the removed apps.

    .DESCRIPTION
        One row per app in AppxRestoreList: a CheckBox with the name shown and the package name (AppxLabelTemplate)
        and where it comes back from. An app that cannot be restored (Source None) gets a disabled checkbox.
        With no removed app, AppxRestoreEmpty shows instead and the Restore button is disabled.
        UI thread only.

    .PARAMETER Apps
        The entries from Get-RemovedAppx.

    .EXAMPLE
        Update-RestoreDebloatView -Apps (Get-RemovedAppx)
    #>
    param(
        [object[]]$Apps = @()
    )

    $wpf_AppxRestoreList.Children.Clear()
    $script:RemovedAppx = @($Apps | Where-Object { $_ })
    $sources = @{
        Local = @("On this PC", "The app's files are still on this PC. They are registered again for your account.")
        Store = @("Microsoft Store", "The app's files are gone. It is installed again from the Microsoft Store with winget.")
        None  = @("Not available", "The app's files are gone and it has no Microsoft Store id, so it cannot be restored here.")
    }

    $template = $psform.TryFindResource("AppxLabelTemplate")
    foreach ($app in @($Apps | Where-Object { $_ } | Sort-Object Content)) {
        $row = New-Object System.Windows.Controls.DockPanel
        $row.Margin = "0,2,0,2"
        $row.ToolTip = $sources[$app.Source][1]

        $source = New-Object System.Windows.Controls.TextBlock
        $source.Text = $sources[$app.Source][0]
        $source.Style = $psform.TryFindResource("KeyText")
        $source.Margin = "12,0,0,0"
        $source.VerticalAlignment = "Center"
        [System.Windows.Controls.DockPanel]::SetDock($source, [System.Windows.Controls.Dock]::Right)
        $row.Children.Add($source) | Out-Null

        $checkBox = New-Object System.Windows.Controls.CheckBox
        # AppxLabelTemplate shows the Tag above the Content: here the name shown above the package name.
        # Invoke-RestoreDebloatRun finds the app by its package name in the Get-RemovedAppx entries it keeps.
        $checkBox.Content = $app.Name
        $checkBox.Tag = $app.Content
        $checkBox.ContentTemplate = $template
        $checkBox.IsEnabled = ($app.Source -ne "None")
        $row.Children.Add($checkBox) | Out-Null

        $wpf_AppxRestoreList.Children.Add($row) | Out-Null
    }

    $count = $wpf_AppxRestoreList.Children.Count
    if ($count -gt 0) {
        $wpf_AppxRestoreSummary.Text = "$count app(s) of the removal list are not installed for your account. Tick the ones to bring back."
        $wpf_AppxRestoreScroll.Visibility = "Visible"
        $wpf_AppxRestoreEmpty.Visibility = "Collapsed"
    } else {
        $wpf_AppxRestoreSummary.Text = "Every app of the removal list is installed for your account."
        $wpf_AppxRestoreScroll.Visibility = "Collapsed"
        $wpf_AppxRestoreEmpty.Visibility = "Visible"
    }
    $wpf_AppxRestoreRun.IsEnabled = ($count -gt 0)
}
