function Update-AppThemeButton {
    <#
    .SYNOPSIS
        Makes the App theme button in the title bar show the window's current theme. UI thread only.

    .DESCRIPTION
        Checked (moon) is dark, unchecked (sun) is light; the button's style picks the icon. The tooltip names the
        theme the next click switches to. Setting IsChecked raises no Click event, so this changes nothing else.

    .EXAMPLE
        Update-AppThemeButton
    #>

    # A MainWindow.xaml from before the App theme button has no button to update
    $button = Get-Variable -Name wpf_AppThemeButton -ValueOnly -ErrorAction Ignore
    if (-not $button) { return }

    $isDark = ($script:AppTheme -eq "Dark")
    $button.IsChecked = $isDark
    $next = if ($isDark) { "light" } else { "dark" }
    $button.ToolTip = "App theme: switch this window to $next. Does not change the Windows theme."
}
