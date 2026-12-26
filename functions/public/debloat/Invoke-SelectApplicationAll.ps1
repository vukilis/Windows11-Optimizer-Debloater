function Invoke-SelectApplicationAll {
    <#

    .SYNOPSIS
        This function select all MS APPX.
    #>

    $DblSelectPanel = $psform.FindName("SetDebloat")
    $DblSelectPanel.Children.Clear()
    $DblGetPanel = $psform.FindName("GetDebloat")
    # Every app is ticked now, so neither preset describes the selection any more
    $wpf_ToggleXboxPreset.IsChecked = $false
    $wpf_ToggleRecommendedPreset.IsChecked = $false
    $checkedCheckboxes = $DblGetPanel.Children
    $checkedCount = 0
    foreach ($cb in $checkedCheckboxes) {
        if ($cb -is [System.Windows.Controls.CheckBox]) {
            $cb.IsChecked = $true
            Add-DebloatListEntry -Name $cb.Content
            $checkedCount++
        }
    }
    $wpf_DblSelected.Content = "Selected: $checkedCount of $($checkedCheckboxes.Count)"
}

