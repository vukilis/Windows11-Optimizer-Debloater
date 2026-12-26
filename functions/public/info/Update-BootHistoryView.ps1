function Update-BootHistoryView {
    <#
    .SYNOPSIS
        Shows the result of Get-BootHistory on the Boot time history card. UI thread only.

    .DESCRIPTION
        Writes a summary into BootHistorySummary: how many boots, and the average time to desktop before and after
        the first tweak. Builds one row per boot in BootHistoryList, newest first: the date, a bar, the times and,
        for a boot after the first tweak, an "After tweaks" badge.
        The bar is as long as the boot took against the slowest boot shown: the solid part is the time to desktop,
        the lighter part the time until Windows settled. A boot after the first tweak has the highlight colour.
        The columns share their width (SharedSizeGroup), so the bars line up. The elements take their look from
        the theme resources (SetResourceReference), so they follow the theme and the Text size slider.

    .PARAMETER History
        The object Get-BootHistory returns.

    .EXAMPLE
        Update-BootHistoryView -History $Task.Result
    #>
    param(
        [Parameter(Mandatory)]
        $History
    )

    $list = $wpf_BootHistoryList
    $list.Children.Clear()
    $invariant = [System.Globalization.CultureInfo]::InvariantCulture
    $seconds = { param($ms) ([double]$ms / 1000).ToString("0.0", $invariant) + " s" }

    $boots = @($History.Boots)
    if ($History.Error) {
        $wpf_BootHistorySummary.Text = "Could not read the boot log: $($History.Error)"
        $list.Visibility = "Collapsed"
        return
    }
    if ($boots.Count -eq 0) {
        $wpf_BootHistorySummary.Text = "Windows has not logged a full boot yet. With Fast startup on, Shut down and start is not a full boot: use Restart."
        $list.Visibility = "Collapsed"
        return
    }

    $text = "The last $($boots.Count) full boots, newest first. Time to desktop is how long Windows took until you could use it; total adds the time until it settled."
    if ($null -eq $History.FirstTweak) {
        $text += " No tweak has been applied with this app yet, so there is nothing to compare."
    } else {
        $first = ([datetime]$History.FirstTweak).ToString("yyyy-MM-dd HH:mm", $invariant)
        if ($null -ne $History.BeforeAverage -and $null -ne $History.AfterAverage -and $History.BeforeAverage -gt 0) {
            $change = (($History.AfterAverage - $History.BeforeAverage) / $History.BeforeAverage) * 100
            $direction = if ($change -le 0) { "faster" } else { "slower" }
            $text += " Average time to desktop: $(& $seconds $History.BeforeAverage) before your first tweak ($first, $($History.BeforeCount) boots) and $(& $seconds $History.AfterAverage) after it ($($History.AfterCount) boots), $([math]::Abs($change).ToString('0', $invariant)) % $direction."
        } elseif ($null -ne $History.AfterAverage) {
            $text += " Every boot shown came after your first tweak ($first), so there is no boot from before to compare with."
        } else {
            $text += " No full boot since your first tweak ($first) yet: restart Windows to see the difference."
        }
    }
    $wpf_BootHistorySummary.Text = $text

    $max = ($boots | Measure-Object -Property BootTime -Maximum).Maximum
    if (-not $max -or $max -le 0) { $max = 1 }
    [System.Windows.Controls.Grid]::SetIsSharedSizeScope($list, $true)

    for ($i = 0; $i -lt $boots.Count; $i++) {
        $boot = $boots[$i]

        $row = New-Object System.Windows.Controls.Border
        $row.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyValueRow")
        if ($i -eq $boots.Count - 1) { $row.BorderThickness = "0" }

        $grid = New-Object System.Windows.Controls.Grid
        foreach ($group in "BootDate", "", "BootTimes", "BootBadge") {
            $column = New-Object System.Windows.Controls.ColumnDefinition
            if ($group) { $column.Width = [System.Windows.GridLength]::Auto; $column.SharedSizeGroup = $group }
            else { $column.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star) }
            $grid.ColumnDefinitions.Add($column)
        }

        $date = New-Object System.Windows.Controls.TextBlock
        $date.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "RowText")
        $date.Text = $boot.Start.ToString("yyyy-MM-dd HH:mm", $invariant)
        $date.Margin = "0,0,16,0"
        [void]$grid.Children.Add($date)

        # The bar: time to desktop, then the time until Windows settled, then the rest up to the slowest boot
        $track = New-Object System.Windows.Controls.Border
        $track.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, "SubtleFillBrush")
        $track.CornerRadius = "4"
        $track.Height = 8
        $track.VerticalAlignment = "Center"
        $track.ToolTip = "Time to desktop $(& $seconds $boot.MainPathBootTime), then $(& $seconds $boot.BootPostBootTime) until Windows settled"
        [System.Windows.Controls.Grid]::SetColumn($track, 1)

        $bar = New-Object System.Windows.Controls.Grid
        $mainPart = [math]::Min([double]$boot.MainPathBootTime, [double]$max)
        $postPart = [math]::Max(0, [math]::Min([double]$boot.BootTime, [double]$max) - $mainPart)
        $restPart = [math]::Max(0, [double]$max - $mainPart - $postPart)
        foreach ($part in $mainPart, $postPart, $restPart) {
            $column = New-Object System.Windows.Controls.ColumnDefinition
            $column.Width = New-Object System.Windows.GridLength($part, [System.Windows.GridUnitType]::Star)
            $bar.ColumnDefinitions.Add($column)
        }
        $mainBrush = if ($boot.AfterTweaks) { "HighlightBrush" } else { "TextTertiaryBrush" }
        $postBrush = if ($boot.AfterTweaks) { "HighlightBorderBrush" } else { "ControlBorderBrush" }
        foreach ($segment in @(@(0, $mainBrush, "4,0,0,4"), @(1, $postBrush, "0,4,4,0"))) {
            $fill = New-Object System.Windows.Controls.Border
            $fill.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, $segment[1])
            $fill.CornerRadius = $segment[2]
            [System.Windows.Controls.Grid]::SetColumn($fill, $segment[0])
            [void]$bar.Children.Add($fill)
        }
        $track.Child = $bar
        [void]$grid.Children.Add($track)

        $times = New-Object System.Windows.Controls.TextBlock
        $times.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyText")
        $times.Text = "$(& $seconds $boot.MainPathBootTime) to desktop, $(& $seconds $boot.BootTime) total"
        $times.TextWrapping = "NoWrap"
        $times.Margin = "16,0,0,0"
        [System.Windows.Controls.Grid]::SetColumn($times, 2)
        [void]$grid.Children.Add($times)

        if ($boot.AfterTweaks) {
            $badge = New-Object System.Windows.Controls.Border
            $badge.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "Badge")
            $badge.Margin = "12,0,0,0"
            $badgeText = New-Object System.Windows.Controls.TextBlock
            $badgeText.Text = "After tweaks"
            $badgeText.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, "FontSizeCaption")
            $badgeText.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, "HighlightTextBrush")
            $badgeText.FontWeight = "SemiBold"
            $badge.Child = $badgeText
            [System.Windows.Controls.Grid]::SetColumn($badge, 3)
            [void]$grid.Children.Add($badge)
        }

        $row.Child = $grid
        [void]$list.Children.Add($row)
    }

    $list.Visibility = "Visible"
}
