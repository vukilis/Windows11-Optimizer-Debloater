function Invoke-ToggleRecommendedPreset {
    <#
    .SYNOPSIS
        Recommended preset of the DEBLOAT tab: ticks every app except the ones most people use.

    .DESCRIPTION
        The apps it keeps have "essential": true in msAppxDebloat.json: Calculator, Camera, Clock, Notepad, Paint,
        Photos, Snipping Tool, Terminal, Sound Recorder, Media Player, Sticky Notes, Outlook, Phone Link, Quick Assist,
        Family Safety, Microsoft Copilot, Movies & TV, and the Xbox app with its sign-in parts and Game Bar.
        Turning it on turns the Gaming preset off, ticks the other apps and builds the removal list from them.
        Turning it off unticks every app and empties the list. UI thread only.

    .EXAMPLE
        Invoke-ToggleRecommendedPreset
    #>

    $wpf_SetDebloat.Children.Clear()
    $state = $wpf_ToggleRecommendedPreset.IsChecked -eq $true
    if ($state) { $wpf_ToggleXboxPreset.IsChecked = $false }   # one preset at a time; setting IsChecked raises no Click

    $essential = @(Invoke-MsAppxDebloat | Where-Object { $_.Essential } | ForEach-Object { [string]$_.Name })

    $checkedCount = 0
    foreach ($cb in $wpf_GetDebloat.Children) {
        if ($cb -isnot [System.Windows.Controls.CheckBox]) { continue }
        if ($state -and $essential -notcontains [string]$cb.Content) {
            $cb.IsChecked = $true
            Add-DebloatListEntry -Name $cb.Content
            $checkedCount++
        } else {
            $cb.IsChecked = $false
        }
    }
    $wpf_DblSelected.Content = "Selected: $checkedCount of $($wpf_GetDebloat.Children.Count)"
}
