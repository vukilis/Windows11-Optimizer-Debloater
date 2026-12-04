function Get-WindowsAppTheme {
    <#
    .SYNOPSIS
        Returns the app mode Windows uses: Dark or Light.

    .DESCRIPTION
        Reads AppsUseLightTheme, the value behind Settings > Personalization > Colors > "Choose your app mode".
        The Dark Theme toggle in the title bar (ToggleDarkMode in tweaks.json) writes the same value.
        Windows treats a missing value as light, and so does this function.

    .OUTPUTS
        String: Dark or Light.

    .EXAMPLE
        if ((Get-WindowsAppTheme) -eq "Light") { ... }
    #>

    # Registry::GetValue returns $null when the key is missing, and the default (1) when only the value is
    $value = [Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize", "AppsUseLightTheme", 1)
    if ($value -eq 0) { return "Dark" }
    return "Light"
}
