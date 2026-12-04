function Initialize-AppTheme {
    <#
    .SYNOPSIS
        Gives the window the Windows app mode (dark or light) and follows it while the window is open.

    .DESCRIPTION
        Applies the current Windows app mode with Set-AppTheme. A DispatcherTimer then reads the setting every
        2 seconds and switches the theme when it changes: from Settings > Personalization > Colors, or from the
        Dark Theme toggle in the title bar. When the change came from outside the app, the timer also sets the
        toggle to match. Setting IsChecked raises no Click event, so this does not run the tweak again.

        Call it once, before ShowDialog() (see closure.ps1). UI thread only.
    #>

    # $script:AppTheme starts as "Dark" (main.ps1), so in dark mode this only sets the logo
    Set-AppTheme -Theme (Get-WindowsAppTheme)

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds(2)
    $timer.Add_Tick({
        $theme = Get-WindowsAppTheme
        if ($theme -eq $script:AppTheme) { return }

        Set-AppTheme -Theme $theme
        $toggle = Get-Variable -Name wpf_ToggleDarkMode -ValueOnly -ErrorAction Ignore
        if ($toggle) { $toggle.IsChecked = ($theme -eq "Dark") }
    })
    $timer.Start()
    $script:AppThemeTimer = $timer

    $psform.Add_Closed({ $script:AppThemeTimer.Stop() })
}
