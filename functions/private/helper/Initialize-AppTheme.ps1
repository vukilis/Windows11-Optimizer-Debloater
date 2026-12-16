function Initialize-AppTheme {
    <#
    .SYNOPSIS
        Gives the window the Windows app mode (dark or light) and follows it while the window is open.

    .DESCRIPTION
        Applies the current Windows app mode with Set-AppTheme. A DispatcherTimer then reads the setting every
        2 seconds. When it changes (from Settings > Personalization > Colors, or from the Dark Theme for Windows
        switch on the OPTIMIZATION tab), the timer:
        - sets that switch (ToggleDarkMode) to match, when the change came from outside the app;
        - switches the window's theme, unless the user has picked a theme with the App theme button in the
          title bar (Invoke-AppThemeButton). That choice holds until the window is closed.
        Setting IsChecked raises no Click event, so this does not run the tweak again.

        Call it once, before ShowDialog() (see closure.ps1). UI thread only.
    #>

    # $script:AppTheme starts as "Dark" (main.ps1), so in dark mode this only sets the logo
    $script:WindowsAppTheme = Get-WindowsAppTheme
    Set-AppTheme -Theme $script:WindowsAppTheme
    Update-AppThemeButton

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds(2)
    $timer.Add_Tick({
        $theme = Get-WindowsAppTheme
        if ($theme -eq $script:WindowsAppTheme) { return }
        $script:WindowsAppTheme = $theme

        $toggle = Get-Variable -Name wpf_ToggleDarkMode -ValueOnly -ErrorAction Ignore
        if ($toggle) { $toggle.IsChecked = ($theme -eq "Dark") }

        if ($script:AppThemeFollowsSystem) {
            Set-AppTheme -Theme $theme
            Update-AppThemeButton
        }
    })
    $timer.Start()
    $script:AppThemeTimer = $timer

    $psform.Add_Closed({ $script:AppThemeTimer.Stop() })
}
