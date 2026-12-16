function Invoke-AppThemeButton {
    <#
    .SYNOPSIS
        Switches the theme of this window only, from the App theme button in the title bar. UI thread only.

    .DESCRIPTION
        Checked is dark, unchecked is light. The choice changes only this window's palette: it writes nothing to
        the registry and does not change Windows. The Dark Theme for Windows switch on the OPTIMIZATION tab
        (ToggleDarkMode in tweaks.json) changes the Windows theme.

        Until the button is first pressed, the window follows the Windows app mode (Initialize-AppTheme). After
        that it keeps the chosen theme until it is closed.

    .PARAMETER IsChecked
        The button's new state: $true for dark, $false for light.

    .EXAMPLE
        Invoke-AppThemeButton -IsChecked $true
    #>
    param ([bool]$IsChecked)

    $script:AppThemeFollowsSystem = $false
    $theme = if ($IsChecked) { "Dark" } else { "Light" }
    Set-AppTheme -Theme $theme
    Update-AppThemeButton
    Write-Host "App theme: $theme" -ForegroundColor Green
}
