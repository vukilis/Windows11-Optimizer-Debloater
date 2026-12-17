function Update-StartupList {
    <#
    .SYNOPSIS
        Builds the rows of the STARTUP tab from the entries Get-StartupEntries returned.

    .DESCRIPTION
        One section per source (Run keys, Startup folders, scheduled tasks), each a Tag="SearchGroup" StackPanel with
        a title, so the search box finds it. Each row is a SettingRow Border with a switch, the name and the command,
        which makes it a search row (see Initialize-SearchFilter). The switch keeps its entry in Tag, and a click on
        it runs Invoke-StartupToggle.
        Reads the search groups again afterwards and applies the text already in the search box.
        UI thread only.

    .PARAMETER Entries
        The entries from Get-StartupEntries.

    .EXAMPLE
        Update-StartupList -Entries (Get-StartupEntries)
    #>
    param(
        [object[]]$Entries = @()
    )

    $list = $wpf_StartupList
    if (-not $list) { return }
    $list.Children.Clear()

    $script:StartupEntries = @($Entries)

    if ($script:StartupEntries.Count -eq 0) {
        $empty = New-Object System.Windows.Controls.TextBlock
        $empty.Text = "No startup apps found."
        $empty.Style = $psform.TryFindResource("BodyText")
        $list.Children.Add($empty) | Out-Null
    }

    $sectionStyle = $psform.TryFindResource("SectionTitle")
    $rowStyle = $psform.TryFindResource("SettingRow")
    $switchStyle = $psform.TryFindResource("ToggleSwitchStyle")
    $nameStyle = $psform.TryFindResource("RowText")
    $commandStyle = $psform.TryFindResource("CardSubtitle")

    $groupOrder = @("Registry: this user", "Registry: all users", "Startup folder: this user", "Startup folder: all users", "Scheduled tasks")
    foreach ($groupName in $groupOrder) {
        $groupEntries = @($script:StartupEntries | Where-Object { $_.Group -eq $groupName } | Sort-Object Name)
        if ($groupEntries.Count -eq 0) { continue }

        $group = New-Object System.Windows.Controls.StackPanel
        $group.Tag = "SearchGroup"
        $group.Margin = "0,0,0,18"

        $title = New-Object System.Windows.Controls.TextBlock
        $title.Text = $groupName
        $title.Style = $sectionStyle
        $title.Margin = "2,0,0,8"
        $group.Children.Add($title) | Out-Null

        foreach ($entry in $groupEntries) {
            $row = New-Object System.Windows.Controls.Border
            $row.Style = $rowStyle

            $panel = New-Object System.Windows.Controls.DockPanel

            # Exactly a ToggleButton, not a CheckBox: Initialize-SearchFilter looks for that type
            $switch = New-Object System.Windows.Controls.Primitives.ToggleButton
            $switch.Style = $switchStyle
            $switch.IsChecked = [bool]$entry.Enabled
            $switch.Tag = $entry
            $switch.ToolTip = "Start with Windows"
            $switch.Margin = "12,0,0,0"
            $switch.VerticalAlignment = "Center"
            [System.Windows.Controls.DockPanel]::SetDock($switch, [System.Windows.Controls.Dock]::Right)
            $switch.Add_Click({
                param($source, $e)
                Invoke-StartupToggle -Toggle $source
            })
            $panel.Children.Add($switch) | Out-Null

            $name = New-Object System.Windows.Controls.TextBlock
            $name.Text = $entry.Name
            $name.Style = $nameStyle
            [System.Windows.Controls.DockPanel]::SetDock($name, [System.Windows.Controls.Dock]::Top)
            $panel.Children.Add($name) | Out-Null

            $command = New-Object System.Windows.Controls.TextBlock
            $command.Text = $entry.Command
            $command.Style = $commandStyle
            $command.TextWrapping = "NoWrap"
            $command.TextTrimming = "CharacterEllipsis"
            $command.ToolTip = $entry.Command
            $panel.Children.Add($command) | Out-Null

            $row.Child = $panel
            $group.Children.Add($row) | Out-Null
        }

        $list.Children.Add($group) | Out-Null
    }

    Update-StartupCount

    # The rows are new: read the search groups again, then apply the text already in the box
    Initialize-SearchFilter -TextBoxName StartupFilter -IconName StartupSearchIconPath -RootName StartupList
    Invoke-SearchFilter -TextBoxName StartupFilter
}
