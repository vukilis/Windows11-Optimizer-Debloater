function Initialize-RestartBadges {
    <#
    .SYNOPSIS
        Shows a "Restart" badge after the label of every tweak that needs a restart of Windows.

    .DESCRIPTION
        A tweak needs a restart when its tweaks.json entry has "RequiresRestart": true. The badge
        (RestartBadge in MainWindow.xaml) tells the user before applying it; the "Restart needed"
        notice in the status bar (Update-RestartNotice) tells them after.

          - CheckBox: gets the RestartLabelTemplate, which shows the label text and the badge. Its
            Content stays the label text, which the search box and the code read.
          - Switch or dropdown: the badge is added to the end of the label TextBlock next to the
            control, as an inline element, so it wraps with the text.

        Call it once from closure.ps1, before Initialize-SearchFilter reads the labels. UI thread only.
    #>

    $template = $psform.TryFindResource("RestartLabelTemplate")
    $badgeStyle = $psform.TryFindResource("RestartBadge")
    if (-not $template -or -not $badgeStyle) { return }   # a MainWindow.xaml from before the badges

    foreach ($name in $sync.configs.tweaks.PSObject.Properties.Name) {
        $tweak = $sync.configs.tweaks.$name
        if ($tweak.PSObject.Properties.Name -notcontains 'RequiresRestart' -or $tweak.RequiresRestart -ne $true) { continue }

        $control = $psform.FindName($name)
        if (-not $control) { continue }

        if ($control -is [System.Windows.Controls.CheckBox]) {
            $control.ContentTemplate = $template
            continue
        }

        # A switch row (DockPanel) or a dropdown (StackPanel) holds the label TextBlock next to the control
        $label = $null
        if ($control.Parent -is [System.Windows.Controls.Panel]) {
            $label = @($control.Parent.Children | Where-Object { $_ -is [System.Windows.Controls.TextBlock] }) | Select-Object -First 1
        }
        if (-not $label) {
            Write-Warning "No label found for the restart badge of '$name'."
            continue
        }

        $badge = New-Object System.Windows.Controls.ContentControl
        $badge.Style = $badgeStyle
        $inline = New-Object System.Windows.Documents.InlineUIContainer($badge)
        $inline.BaselineAlignment = [System.Windows.BaselineAlignment]::Center
        $label.Inlines.Add($inline)
    }
}
