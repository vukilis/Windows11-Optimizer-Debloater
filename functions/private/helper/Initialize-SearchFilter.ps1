function Initialize-SearchFilter {
    <#
    .SYNOPSIS
        Connects a search box that filters a list by name as you type: the apps of the INSTALL tab, the startup apps of the STARTUP tab or the tweaks of the OPTIMIZATION tab.

    .DESCRIPTION
        Reads the search groups under the root element once, into $script:SearchFilters[<TextBoxName>]. A group is an
        element with Tag="SearchGroup" in MainWindow.xaml: an app category, a card of tweaks or a section of switches.
        In a group:
        - the first TextBlock is the title of the group: the category name, the card title or the section title;
        - every CheckBox is a row, and so is every Border whose panel holds a switch (a ToggleButton, as on the
          OPTIMIZATION tab) or a dropdown tweak (a ComboBox) next to its label, or a CheckBox next to a value in a DockPanel
          (the Disk cleanup rows, which match on the checkbox label only) or under a heading in a StackPanel (Power plan);
        - anything else (a subtitle, the DNS picker) shows and hides with the group.
        Each row keeps the text the search looks in: its label in the window and, with -Config, the Content of its entry.

        Typing in the box runs Invoke-SearchFilter. Clicking the icon at the end of the box clears it.
        Call it once per box, before ShowDialog() and after the rows exist: closure.ps1 creates the INSTALL apps first.
        A list whose rows are built later (the STARTUP tab, see Update-StartupList) calls it again after each
        rebuild: that reads the groups again and does not connect the box a second time.
        UI thread only.

    .PARAMETER TextBoxName
        Name of the search TextBox in MainWindow.xaml.

    .PARAMETER IconName
        Name of the Path at the end of the box, which shows the search glyph or the reset X (see Set-SearchIcon).

    .PARAMETER RootName
        Name of the element that holds the groups.

    .PARAMETER Config
        Config entries keyed by control name, such as $sync.configs.tweaks. A row then also matches the Content of its
        entry, which helps where the label in the window says it differently.

    .EXAMPLE
        Initialize-SearchFilter -TextBoxName CheckboxFilter -IconName SearchIconPath -RootName AppCatalog

    .EXAMPLE
        Initialize-SearchFilter -TextBoxName TweakFilter -IconName TweakSearchIconPath -RootName TweaksList -Config $sync.configs.tweaks
    #>
    param(
        [Parameter(Mandatory)][string]$TextBoxName,
        [Parameter(Mandatory)][string]$IconName,
        [Parameter(Mandatory)][string]$RootName,
        [object]$Config
    )

    # A MainWindow.xaml from before this search box has no such elements: the list then shows everything
    $textBox = $psform.FindName($TextBoxName)
    $root = $psform.FindName($RootName)
    if (-not $textBox -or -not $root) {
        Write-Warning "Search box '$TextBoxName' or list '$RootName' is not in MainWindow.xaml, so that list has no search"
        return
    }

    $configNames = @()
    if ($Config) { $configNames = @($Config.PSObject.Properties.Name) }
    $switchType = [System.Windows.Controls.Primitives.ToggleButton]   # exact type: CheckBox and RadioButton derive from it

    # Walk the logical tree, which exists before a tab is first shown (the visual tree does not).
    # Children go on the stack in reverse, so they come off in document order and a group's first TextBlock is its title.
    $groups = New-Object System.Collections.Generic.List[object]
    $pending = New-Object System.Collections.Generic.Stack[object]
    $pending.Push($root)
    while ($pending.Count -gt 0) {
        $node = $pending.Pop()

        if (-not ($node -is [System.Windows.FrameworkElement] -and "$($node.Tag)" -eq "SearchGroup")) {
            $children = @([System.Windows.LogicalTreeHelper]::GetChildren($node) | Where-Object { $_ -is [System.Windows.DependencyObject] })
            for ($i = $children.Count - 1; $i -ge 0; $i--) { $pending.Push($children[$i]) }
            continue
        }

        $title = ""
        $rows = New-Object System.Collections.Generic.List[object]
        $inner = New-Object System.Collections.Generic.Stack[object]
        $children = @([System.Windows.LogicalTreeHelper]::GetChildren($node) | Where-Object { $_ -is [System.Windows.DependencyObject] })
        for ($i = $children.Count - 1; $i -ge 0; $i--) { $inner.Push($children[$i]) }

        while ($inner.Count -gt 0) {
            $item = $inner.Pop()
            $row = $null
            $control = $null
            $labels = New-Object System.Collections.Generic.List[string]

            if ($item -is [System.Windows.Controls.CheckBox]) {
                $row = $item
                $control = $item
                $labels.Add("$($item.Content)")
            }
            elseif ($item -is [System.Windows.Controls.Border] -and $item.Child -is [System.Windows.Controls.Panel]) {
                foreach ($part in $item.Child.Children) {
                    if ($part.GetType() -eq $switchType -or $part -is [System.Windows.Controls.ComboBox]) { $control = $part }
                    elseif ($part -is [System.Windows.Controls.CheckBox] -and $item.Child -is [System.Windows.Controls.Panel]) { $control = $part }
                    elseif ($part -is [System.Windows.Controls.TextBlock]) { $labels.Add($part.Text) }
                }
                if ($control) { $row = $item }
                # A checkbox next to a value (the Disk cleanup rows): the search looks only in the checkbox label, not in the size.
                # A checkbox under a heading (a StackPanel, as Power plan in Misc tweaks) matches the heading too.
                if ($control -is [System.Windows.Controls.CheckBox]) {
                    if ($item.Child -is [System.Windows.Controls.DockPanel]) { $labels.Clear() }
                    $labels.Add("$($control.Content)")
                }
            }

            if ($null -eq $row) {
                if ($item -is [System.Windows.Controls.TextBlock] -and -not $title) { $title = $item.Text }
                $children = @([System.Windows.LogicalTreeHelper]::GetChildren($item) | Where-Object { $_ -is [System.Windows.DependencyObject] })
                for ($i = $children.Count - 1; $i -ge 0; $i--) { $inner.Push($children[$i]) }
                continue
            }

            if ($control.Name -and $configNames -contains $control.Name) {
                $entry = $Config.($control.Name)
                if ($entry.PSObject.Properties.Name -contains "Content") { $labels.Add("$($entry.Content)") }
            }

            # One label per line, so a search never matches across the end of one label and the start of the next
            $rows.Add([PSCustomObject]@{ Element = $row; Text = ($labels -join "`n") })
        }

        $groups.Add([PSCustomObject]@{ Element = $node; Title = $title; Rows = $rows.ToArray() })
    }

    # A list built at run time (the STARTUP tab) calls this again after each rebuild: read the groups again,
    # but connect the box and its icon only the first time
    $connected = $script:SearchFilters.ContainsKey($TextBoxName)

    $script:SearchFilters[$TextBoxName] = [PSCustomObject]@{
        TextBox = $textBox
        Icon    = $psform.FindName($IconName)
        Groups  = $groups.ToArray()
    }
    if ($connected) { return }

    $textBox.Add_TextChanged({
        param($source, $e)
        Invoke-SearchFilter -TextBoxName $source.Name
    })

    $icon = $script:SearchFilters[$TextBoxName].Icon
    if ($icon) {
        $icon.Add_MouseLeftButtonDown({
            param($source, $e)
            foreach ($search in $script:SearchFilters.Values) {
                if ([object]::ReferenceEquals($search.Icon, $source) -and -not [string]::IsNullOrWhiteSpace($search.TextBox.Text)) {
                    $search.TextBox.Text = ""    # TextChanged runs Invoke-SearchFilter
                }
            }
        })
    }
}
