function Update-UpgradesView {
    <#
    .SYNOPSIS
        Shows the Available upgrades group at the top of the INSTALL app list, one row per package.

    .DESCRIPTION
        Each row is a Border with a DockPanel: the installed and the available version on the right, and a CheckBox
        with the package name (its Get-AvailableUpgrades entry in Tag). That makes it a search row that matches on the
        name (see Initialize-SearchFilter), so the INSTALL search box filters it too.
        The group sits in UpgradesPanel, which this shows; the search shows and hides only the group inside it, so the
        list stays hidden until the first check. Reads the search groups again and applies the text already in the box.
        UI thread only.

    .PARAMETER Manager
        winget or choco: the package manager the list came from.

    .PARAMETER Packages
        The entries from Get-AvailableUpgrades. Pass the rows that are left to show the list again after an upgrade.

    .EXAMPLE
        Update-UpgradesView -Manager winget -Packages (Get-AvailableUpgrades -Manager winget)
    #>
    param(
        [string]$Manager = "winget",
        [object[]]$Packages = @()
    )

    $list = $wpf_UpgradesList
    if (-not $list) { return }
    $list.Children.Clear()

    $script:UpgradesManager = $Manager   # Invoke-UpgradeAvailable shows the rows that are left from the same manager
    $managerName = if ($Manager -eq "choco") { "Chocolatey" } else { "winget" }
    $arrow = [string][char]0x2192
    $versionStyle = $psform.TryFindResource("KeyText")

    foreach ($package in @($Packages | Where-Object { $_ } | Sort-Object Name)) {
        $row = New-Object System.Windows.Controls.Border
        $row.Margin = "0,0,0,2"
        $row.ToolTip = "$($package.Id)" + $(if ($package.Source) { " ($($package.Source))" } else { "" })

        $panel = New-Object System.Windows.Controls.DockPanel

        $versions = New-Object System.Windows.Controls.TextBlock
        $versions.Text = "$($package.Version)  $arrow  $($package.Available)"
        $versions.Style = $versionStyle
        $versions.Margin = "12,0,0,0"
        $versions.VerticalAlignment = "Center"
        [System.Windows.Controls.DockPanel]::SetDock($versions, [System.Windows.Controls.Dock]::Right)
        $panel.Children.Add($versions) | Out-Null

        $checkBox = New-Object System.Windows.Controls.CheckBox
        $checkBox.Content = $package.Name
        $checkBox.Tag = $package
        $panel.Children.Add($checkBox) | Out-Null

        $row.Child = $panel
        $list.Children.Add($row) | Out-Null
    }

    $count = $list.Children.Count
    if ($count -gt 0) {
        $wpf_UpgradesSummary.Text = "$count upgrade(s) available from $managerName, for every app on this PC, not only the catalog. Tick the apps to upgrade, or upgrade them all."
    } else {
        $wpf_UpgradesSummary.Text = "Every app that $managerName knows is up to date."
    }
    $wpf_UpgradesRunSelected.IsEnabled = ($count -gt 0)
    $wpf_UpgradesRunAll.IsEnabled = ($count -gt 0)
    $wpf_UpgradesPanel.Visibility = "Visible"

    # The rows are new: read the search groups again, then apply the text already in the box
    Initialize-SearchFilter -TextBoxName CheckboxFilter -IconName SearchIconPath -RootName AppCatalog
    Invoke-SearchFilter -TextBoxName CheckboxFilter

    $scroll = $wpf_AppCatalog.Parent
    if ($scroll -is [System.Windows.Controls.ScrollViewer]) { $scroll.ScrollToTop() }
}
