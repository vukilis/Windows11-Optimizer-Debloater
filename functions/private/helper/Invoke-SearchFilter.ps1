function Invoke-SearchFilter {
    <#
    .SYNOPSIS
        Filters a list by the text in its search box: the apps of the INSTALL tab or the tweaks of the OPTIMIZATION tab.

    .DESCRIPTION
        A row shows when its text (see Initialize-SearchFilter) contains the search text, case ignored, without the
        spaces around it. A group shows when one of its rows matches, and shows whole when its title matches, so
        "Browsers" lists every browser and "DNS" finds the DNS card. An empty box shows every row.

        A hidden row keeps its tick, so Install and Run tweaks still use it.
        On the INSTALL tab the category buttons and the header arrows still apply: they hide the header and the
        grid inside a group, and the search hides the group around them.

    .PARAMETER TextBoxName
        Name of the search box, as given to Initialize-SearchFilter.

    .EXAMPLE
        Invoke-SearchFilter -TextBoxName CheckboxFilter
    #>
    param(
        [Parameter(Mandatory)][string]$TextBoxName
    )

    if (-not $script:SearchFilters.ContainsKey($TextBoxName)) { return }
    $search = $script:SearchFilters[$TextBoxName]

    $filter = "$($search.TextBox.Text)".Trim()
    $showAll = ($filter.Length -eq 0)

    foreach ($group in $search.Groups) {
        $showGroup = $showAll -or ($group.Title.IndexOf($filter, [StringComparison]::OrdinalIgnoreCase) -ge 0)
        $anyRow = $false

        foreach ($row in $group.Rows) {
            $match = $showGroup -or ($row.Text.IndexOf($filter, [StringComparison]::OrdinalIgnoreCase) -ge 0)
            $row.Element.Visibility = if ($match) { "Visible" } else { "Collapsed" }
            if ($match) { $anyRow = $true }
        }

        $group.Element.Visibility = if ($showGroup -or $anyRow) { "Visible" } else { "Collapsed" }

        # A folded group (Initialize-CollapsibleGroups) opens while the box holds text, so its matches show,
        # and folds again when the box is cleared
        foreach ($collapsible in $script:CollapsibleGroups) {
            if ([object]::ReferenceEquals($collapsible.Group, $group.Element)) {
                Set-CollapsibleGroup -Group $collapsible -Expanded ((-not $showAll) -or (-not $collapsible.Collapsed))
            }
        }
    }

    Set-SearchIcon -Icon $search.Icon -Filter $filter
}
