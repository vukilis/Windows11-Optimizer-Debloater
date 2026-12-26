function Initialize-ResponsiveLayout {
    <#
    .SYNOPSIS
        Adapts the layout to the window width: collapses the sidebar to icons on narrow windows and
        sets how many columns the INSTALL apps, the OPTIMIZATION presets and the CONFIG tools use.

    .DESCRIPTION
        - When the main grid is narrower than $script:CompactSidebarWidth, DockerPanel.Tag is set to
          "Compact". The styles in MainWindow.xaml then hide the sidebar labels and narrow the
          sidebar to its icons. The labels stay available as tooltips.
        - When AppCatalog changes width, every Category*Panel UniformGrid on the INSTALL tab gets as
          many columns as fit at $script:AppColumnMinWidth each.
        - ClassicToolsGrid on the CONFIG tab does the same with $script:ToolColumnMinWidth.
        - PresetTiles on the OPTIMIZATION tab shows its presets in 4, 2 or 1 columns, with
          $script:PresetColumnMinWidth times the text size (Set-FontScale) as the least width of each.

        Widths are in layout units, before the fallback scale Initialize-WindowSize applies on very
        small screens. Call it once, before ShowDialog() (see closure.ps1). UI thread only.
    #>

    $script:CompactSidebarWidth = 1180
    $script:AppColumnMinWidth = 240    # an app card: checkbox, icon and a name of about 23 characters before it is trimmed
    $script:ToolColumnMinWidth = 190
    $script:PresetColumnMinWidth = 200 # a preset tile: icon, name with a short line, and the check mark
    $script:AppCatalogPanels = @(
        $wpf_CategoryDevelopmentPanel, $wpf_CategoryMicrosoftToolsPanel, $wpf_CategoryBrowsersPanel,
        $wpf_CategoryCommunicationsPanel, $wpf_CategoryGamingLaunchersPanel, $wpf_CategoryProToolsPanel,
        $wpf_CategoryDocumentPanel, $wpf_CategoryMultimediaToolsPanel, $wpf_CategorySelfhostedPanel,
        $wpf_CategoryUtilitiesPanel
    ) | Where-Object { $null -ne $_ }

    if ($wpf_MainGrid -and $wpf_DockerPanel) {
        $wpf_MainGrid.Add_SizeChanged({
            # ActualWidth is measured before the LayoutTransform, so it already accounts for the fallback scale
            $mode = if ($wpf_MainGrid.ActualWidth -lt $script:CompactSidebarWidth) { "Compact" } else { $null }
            if ($wpf_DockerPanel.Tag -ne $mode) { $wpf_DockerPanel.Tag = $mode }
        })
    }

    # A MainWindow.xaml from before the responsive layout has neither element: keep its fixed columns
    $catalog = Get-Variable -Name wpf_AppCatalog -ValueOnly -ErrorAction Ignore
    if ($catalog) {
        $catalog.Add_SizeChanged({
            param($source, $e)
            $columns = Get-ResponsiveColumnCount -Width $e.NewSize.Width -MinColumnWidth $script:AppColumnMinWidth
            if ($columns -lt 1) { return }
            foreach ($panel in $script:AppCatalogPanels) {
                if ($panel.Columns -ne $columns) { $panel.Columns = $columns }
            }
        })
    }

    # Tool buttons on the CONFIG tab. The grid stretches, so a new column count only changes its height.
    $toolsGrid = Get-Variable -Name wpf_ClassicToolsGrid -ValueOnly -ErrorAction Ignore
    if ($toolsGrid) {
        $toolsGrid.Add_SizeChanged({
            param($source, $e)
            $columns = Get-ResponsiveColumnCount -Width $e.NewSize.Width -MinColumnWidth $script:ToolColumnMinWidth
            if ($columns -ge 1 -and $source.Columns -ne $columns) { $source.Columns = $columns }
        })
    }

    # Preset tiles on the OPTIMIZATION tab. A new text size changes their height, so it raises SizeChanged too.
    $presetTiles = Get-Variable -Name wpf_PresetTiles -ValueOnly -ErrorAction Ignore
    if ($presetTiles) {
        $presetTiles.Add_SizeChanged({
            param($source, $e)
            $columns = Get-ResponsiveColumnCount -Width $e.NewSize.Width -MinColumnWidth ($script:PresetColumnMinWidth * $script:FontScale)
            if ($columns -lt 1) { return }
            # Four presets: three columns would leave one alone in the second row
            $columns = if ($columns -ge 4) { 4 } elseif ($columns -ge 2) { 2 } else { 1 }
            if ($source.Columns -ne $columns) { $source.Columns = $columns }
        })
    }
}

function Get-ResponsiveColumnCount {
    <#
    .SYNOPSIS
        Returns how many columns of at least MinColumnWidth fit in Width: at least 1, or 0 when the
        width is not known yet.
    #>
    param (
        [double]$Width,
        [double]$MinColumnWidth
    )
    if ($Width -le 0 -or $MinColumnWidth -le 0) { return 0 }
    return [int][Math]::Max(1, [Math]::Floor($Width / $MinColumnWidth))
}
