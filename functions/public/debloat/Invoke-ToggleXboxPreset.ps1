function Invoke-ToggleXboxPreseta {
    <#

    .SYNOPSIS
        Gaming preset of the DEBLOAT tab.
    .DESCRIPTION
        Selects every app in the removal list except the Xbox apps, so games and Xbox features keep working.
        Games installed from the Microsoft Store are not included.
    #>

    $DblSelectPanel = $psform.FindName("SetDebloat")
    $DblSelectPanel.Children.Clear()
    $DblGetPanel = $psform.FindName("GetDebloat")
    $checkedCheckboxes = $DblGetPanel.Children
    $state = $wpf_ToggleXboxPreset.IsChecked
    if ($state) { $wpf_ToggleRecommendedPreset.IsChecked = $false }   # one preset at a time; setting IsChecked raises no Click
    
    # Apps the preset keeps. Names must match msAppxDebloat.json; Microsoft.GamingApp is the Xbox app.
    $xboxApps = @(
        "Microsoft.GamingApp", "Microsoft.Xbox.TCUI", "Microsoft.XboxGamingOverlay",
        "Microsoft.XboxSpeechToTextOverlay", "Microsoft.XboxIdentityProvider"
    )

    $checkedCount = 0
    foreach ($cb in $checkedCheckboxes) {
        if ($cb -is [System.Windows.Controls.CheckBox]){
            if ($state -and $xboxApps -notcontains $cb.Content) {
                $cb.IsChecked = $true
                Add-DebloatListEntry -Name $cb.Content
                $checkedCount++
            } else {
                $cb.IsChecked = $false
            }
        }
    }
    $wpf_DblSelected.Content = "Selected: $checkedCount of $($checkedCheckboxes.Count)"
}

