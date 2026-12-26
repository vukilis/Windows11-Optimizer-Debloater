function Update-DnsBenchmarkView {
    <#
    .SYNOPSIS
        Lists the results of the DNS speed test on the DNS card, fastest first. UI thread only.

    .DESCRIPTION
        One row per provider in DnsBenchmarkList: the name and the median response time, or "timeout" when the server
        did not answer. The fastest provider is highlighted. The tooltip of a row shows the server that was measured.

    .PARAMETER Results
        The results of Invoke-DnsBenchmark: Name, Server and Median (milliseconds, or $null for a timeout).

    .EXAMPLE
        Update-DnsBenchmarkView -Results $Task.Result.Results
    #>
    param(
        [object[]]$Results = @()
    )

    $list = $wpf_DnsBenchmarkList
    if (-not $list) { return }
    $list.Children.Clear()

    $invariant = [System.Globalization.CultureInfo]::InvariantCulture
    $answered = @($Results | Where-Object { $_ -and $null -ne $_.Median } | Sort-Object Median)
    $silent = @($Results | Where-Object { $_ -and $null -eq $_.Median })
    $rows = @($answered) + @($silent)

    for ($i = 0; $i -lt $rows.Count; $i++) {
        $result = $rows[$i]
        $fastest = ($i -eq 0 -and $answered.Count -gt 0)

        $row = New-Object System.Windows.Controls.Border
        $row.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyValueRow")
        if ($i -eq $rows.Count - 1) { $row.BorderThickness = "0" }
        $row.ToolTip = if ($null -ne $result.Median) { "Server $($result.Server)" } else { "Server $($result.Server) did not answer unencrypted DNS queries (UDP port 53)" }

        $panel = New-Object System.Windows.Controls.DockPanel

        $time = New-Object System.Windows.Controls.TextBlock
        $time.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "KeyText")
        $time.Text = if ($null -ne $result.Median) { "$(([double]$result.Median).ToString('0.0', $invariant)) ms" } else { "timeout" }
        $time.TextWrapping = "NoWrap"
        $time.Margin = "12,0,0,0"
        [System.Windows.Controls.DockPanel]::SetDock($time, [System.Windows.Controls.Dock]::Right)
        [void]$panel.Children.Add($time)

        $name = New-Object System.Windows.Controls.TextBlock
        $name.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, "RowText")
        $name.Text = $result.Name
        [void]$panel.Children.Add($name)

        if ($fastest) {
            $time.Text = "Fastest, $($time.Text)"
            foreach ($text in $name, $time) {
                $text.FontWeight = "SemiBold"
                $text.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, "HighlightTextBrush")
            }
        }

        $row.Child = $panel
        [void]$list.Children.Add($row)
    }

    if ($answered.Count -gt 0) {
        $text = "Median response time from this PC, fastest first. To use a provider, pick it above and press Apply DNS."
        if ($silent.Count -gt 0) { $text += " Do not pick one that shows timeout: it did not answer, so websites may not open with it." }
    } else {
        $text = "No DNS server answered. Check the internet connection, or a firewall that blocks DNS."
    }
    $wpf_DnsBenchmarkSummary.Text = $text
    $wpf_DnsBenchmarkSummary.Visibility = "Visible"
    $list.Visibility = "Visible"
}
