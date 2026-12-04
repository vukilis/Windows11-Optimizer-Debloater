function Invoke-ToggleXboxPreseta {
    <#

    .SYNOPSIS
        XBOX preset to help when debloating.
    .DESCRIPTION
        This will remove ALL Microsoft store apps other than the essentials to make winget and xbox work. 
        Games installed by MS Store ARE NOT INCLUDED!
    #>

    $DblSelectPanel = $psform.FindName("SetDebloat")
    $DblSelectPanel.Children.Clear()
    $DblGetPanel = $psform.FindName("GetDebloat")
    $checkedCheckboxes = $DblGetPanel.Children
    $state = $wpf_ToggleXboxPreset.IsChecked
    
    # Apps the preset keeps. Names must match msAppxDebloat.json; Microsoft.GamingApp is the Xbox app.
    $xboxApps = @(
        "Microsoft.BingWeather", "Microsoft.GamingApp", "Microsoft.Xbox.TCUI", "Microsoft.XboxGamingOverlay",
        "Microsoft.XboxSpeechToTextOverlay", "Microsoft.XboxIdentityProvider", "Microsoft.ZuneMusic"
    )

    $checkedCount = 0
    foreach ($cb in $checkedCheckboxes) {
        if ($cb -is [System.Windows.Controls.CheckBox]){
            if ($state -and $xboxApps -notcontains $cb.Content) {
                $cb.IsChecked = $true
                AddCustomLabel -content $cb.Content -panel $DblSelectPanel
                $checkedCount++
            } else {
                $cb.IsChecked = $false
            }
        }
    }
    $wpf_DblSelected.Content = "Selected: $checkedCount of $($checkedCheckboxes.Count)"
}

