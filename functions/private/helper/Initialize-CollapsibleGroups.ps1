function Initialize-CollapsibleGroups {
    <#
    .SYNOPSIS
        Lets the user fold and unfold the groups under an element by clicking their titles: the cards and switch sections of the OPTIMIZATION tab.

    .DESCRIPTION
        Finds every Border with Tag="CollapseHeader" under the root element in MainWindow.xaml. Its body is the element
        with Tag="CollapseBody" that follows it in the same panel, and its arrow is the Path inside it.
        Clicking the header hides or shows the body and turns the arrow (Set-CollapsibleGroup).
        Each group goes to $script:CollapsibleGroups, with the Tag="SearchGroup" element around it, so Invoke-SearchFilter
        can unfold the groups while the search box holds text and fold them back when it is cleared.
        Call it once, before ShowDialog(). UI thread only.

    .PARAMETER RootName
        Name of the element that holds the groups.

    .EXAMPLE
        Initialize-CollapsibleGroups -RootName TweaksList
    #>
    param(
        [Parameter(Mandatory)][string]$RootName
    )

    $root = $psform.FindName($RootName)
    if (-not $root) {
        Write-Warning "List '$RootName' is not in MainWindow.xaml, so its groups cannot be folded"
        return
    }

    # Walk the logical tree, which exists before a tab is first shown (the visual tree does not)
    $pending = New-Object System.Collections.Generic.Stack[object]
    $pending.Push($root)
    while ($pending.Count -gt 0) {
        $node = $pending.Pop()
        foreach ($child in [System.Windows.LogicalTreeHelper]::GetChildren($node)) {
            if ($child -is [System.Windows.DependencyObject]) { $pending.Push($child) }
        }
        if (-not ($node -is [System.Windows.Controls.Border] -and "$($node.Tag)" -eq "CollapseHeader")) { continue }

        $panel = $node.Parent
        if (-not ($panel -is [System.Windows.Controls.Panel])) { continue }
        $index = $panel.Children.IndexOf($node)
        $body = $null
        for ($i = $index + 1; $i -lt $panel.Children.Count; $i++) {
            if ("$($panel.Children[$i].Tag)" -eq "CollapseBody") { $body = $panel.Children[$i]; break }
        }
        if (-not $body) {
            Write-Warning "A collapsible header under '$RootName' has no Tag=""CollapseBody"" after it"
            continue
        }

        $arrow = $null
        if ($node.Child -is [System.Windows.Controls.Panel]) {
            $arrow = @($node.Child.Children | Where-Object { $_ -is [System.Windows.Shapes.Path] }) | Select-Object -First 1
        }

        # The search group around the header, so Invoke-SearchFilter knows which search box it belongs to
        $group = $panel
        while ($group -and "$($group.Tag)" -ne "SearchGroup") { $group = $group.Parent }

        $script:CollapsibleGroups.Add([PSCustomObject]@{
            Header    = $node
            Body      = $body
            Arrow     = $arrow
            Group     = $group
            Collapsed = $false
        })

        # Handle the press, or it bubbles up to the window, whose DragMove() swallows the release below
        $node.Add_MouseLeftButtonDown({ param($source, $e) $e.Handled = $true })
        $node.Add_MouseLeftButtonUp({
            param($source, $e)
            foreach ($collapsible in $script:CollapsibleGroups) {
                if (-not [object]::ReferenceEquals($collapsible.Header, $source)) { continue }
                # Go by what the user sees: while a search unfolds a folded group, a click folds it
                $expand = ($collapsible.Body.Visibility -ne [System.Windows.Visibility]::Visible)
                $collapsible.Collapsed = -not $expand
                Set-CollapsibleGroup -Group $collapsible -Expanded $expand
            }
        })
    }
}
