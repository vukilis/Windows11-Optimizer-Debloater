function Set-SearchIcon {
    <#
    .SYNOPSIS
        Shows the search glyph at the end of an empty search box, and the reset glyph (an X that clears the box) when the box holds a filter.

    .PARAMETER Icon
        The Path at the end of the search box: SearchIconPath (INSTALL) or TweakSearchIconPath (OPTIMIZATION).

    .PARAMETER Filter
        The text in the search box.

    .EXAMPLE
        Set-SearchIcon -Icon $wpf_SearchIconPath -Filter $wpf_CheckboxFilter.Text
    #>
    param(
        [System.Windows.Shapes.Path]$Icon,
        [string]$Filter
    )

    if ($null -eq $Icon) { return }

    if ([string]::IsNullOrWhiteSpace($Filter)) {
        $glyph = $Icon.TryFindResource("SearchIcon")
        $Icon.ToolTip = "Search"
    }
    else {
        $glyph = $Icon.TryFindResource("ResetIcon")
        $Icon.ToolTip = "Reset Search"
    }

    # The glyphs are Geometry resources in MainWindow.xaml; keep the current one if the XAML has no such resource
    if ($glyph) { $Icon.Data = $glyph }
}
