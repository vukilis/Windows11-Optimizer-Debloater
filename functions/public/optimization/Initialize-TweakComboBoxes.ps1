function Initialize-TweakComboBoxes {
    <#
    .SYNOPSIS
        Fills the dropdown tweaks (Type "ComboBox" in tweaks.json) and connects them, so a choice applies right away.

    .DESCRIPTION
        For each ComboBox entry that has a ComboBox of the same name in MainWindow.xaml:
        - adds one item per ComboItems entry, with its ComboDescriptions text as the item's tooltip;
        - selects the option that matches the registry now (Get-TweakComboSelection), or no option when none does;
        - runs Invoke-TweakComboBox when the user picks an option.
        The handler is connected after the first selection, so opening the window changes nothing.
        UI thread only. Call it once, before ShowDialog().

    .EXAMPLE
        Initialize-TweakComboBoxes
    #>

    foreach ($name in $sync.configs.tweaks.PSObject.Properties.Name) {
        $entry = $sync.configs.tweaks.$name
        if ($entry.Type -ne "ComboBox") { continue }

        $combo = $psform.FindName($name)
        if ($combo -isnot [System.Windows.Controls.ComboBox]) {
            Write-Warning "Dropdown tweak '$name' has no ComboBox named '$name' in MainWindow.xaml"
            continue
        }

        $options = @($entry.ComboItems)
        $hasDescriptions = $entry.PSObject.Properties.Name -contains 'ComboDescriptions'
        foreach ($option in $options) {
            $item = New-Object System.Windows.Controls.ComboBoxItem
            $item.Content = $option
            if ($hasDescriptions -and $entry.ComboDescriptions.PSObject.Properties.Name -contains $option) {
                $item.ToolTip = $entry.ComboDescriptions.$option
            }
            [void]$combo.Items.Add($item)
        }

        $selected = Get-TweakComboSelection -Entry $entry
        $index = -1
        if ($null -ne $selected) { $index = [array]::IndexOf($options, $selected) }
        $combo.SelectedIndex = $index
        $script:TweakComboState[$name] = $index

        $combo.Add_SelectionChanged({
            param($source, $e)
            Invoke-TweakComboBox -Name $source.Name
        })
    }
}
