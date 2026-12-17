function Update-ReliabilityView {
    <#
    .SYNOPSIS
        Shows the result of Get-ReliabilityHistory on the Reliability history card. UI thread only.

    .DESCRIPTION
        Writes a summary into ReliabilitySummary and builds one section per kind of problem in ReliabilityList: its
        title with the count, then a row per source (the app, the update or the stop code) with how often and when last.
        At most 10 rows per section; the rest are counted in a last line. The elements take their look from the
        theme resources (SetResourceReference), so they follow the theme and the Text size slider.

    .PARAMETER History
        The object Get-ReliabilityHistory returns.

    .EXAMPLE
        Update-ReliabilityView -History $Task.Result
    #>
    param (
        [Parameter(Mandatory)]
        $History
    )

    $list = $wpf_ReliabilityList
    $list.Children.Clear()

    $shown = @($History.Groups | Where-Object { $_.Count -gt 0 })
    if ($History.Total -eq 0) {
        $wpf_ReliabilitySummary.Text = "No app crashes, blue screens or failed updates in the last $($History.Days) days."
        $list.Visibility = "Collapsed"
        return
    }

    $parts = @($shown | ForEach-Object { "$($_.Count) $($_.Title.ToLower())" })
    $wpf_ReliabilitySummary.Text = "$($History.Total) problems in the last $($History.Days) days: $($parts -join ', '). Read from $($History.Source)."

    $maxRows = 10
    $first = $true
    foreach ($group in $shown) {
        $title = New-Object System.Windows.Controls.TextBlock
        $title.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "SectionTitle")
        $title.Text = "$($group.Title) ($($group.Count))"
        $title.Margin = if ($first) { "0,0,0,4" } else { "0,14,0,4" }
        $first = $false
        [void]$list.Children.Add($title)

        $items = @($group.Items)
        $rowCount = [math]::Min($items.Count, $maxRows)
        for ($i = 0; $i -lt $rowCount; $i++) {
            $item = $items[$i]

            $row = New-Object System.Windows.Controls.Border
            $row.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyValueRow")
            if ($i -eq $rowCount - 1) { $row.BorderThickness = "0" }

            $panel = New-Object System.Windows.Controls.DockPanel

            $when = New-Object System.Windows.Controls.TextBlock
            $when.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyText")
            $times = if ($item.Count -eq 1) { "once" } else { "$($item.Count) times" }
            $last = ([datetime]$item.Last).ToString("yyyy-MM-dd HH:mm", [System.Globalization.CultureInfo]::InvariantCulture)
            $when.Text = "$times, last $last"
            $when.Margin = "16,0,0,0"
            [System.Windows.Controls.DockPanel]::SetDock($when, [System.Windows.Controls.Dock]::Right)
            [void]$panel.Children.Add($when)

            $name = New-Object System.Windows.Controls.TextBlock
            $name.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "RowText")
            $name.Text = $item.Name
            $name.TextTrimming = "CharacterEllipsis"
            $name.TextWrapping = "NoWrap"
            $name.ToolTip = $item.Name
            [void]$panel.Children.Add($name)

            $row.Child = $panel
            [void]$list.Children.Add($row)
        }

        if ($items.Count -gt $maxRows) {
            $more = New-Object System.Windows.Controls.TextBlock
            $more.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyText")
            $more.Text = "and $($items.Count - $maxRows) more"
            $more.Margin = "0,4,0,0"
            [void]$list.Children.Add($more)
        }
    }

    $list.Visibility = "Visible"
}
