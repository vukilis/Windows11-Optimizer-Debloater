function Set-AppTheme {
    <#
    .SYNOPSIS
        Switches the window between its dark and light palette and shows the matching logo. UI thread only.

    .DESCRIPTION
        MainWindow.xaml defines the dark palette as the window's own brushes, and the light palette in the
        LightPalette dictionary under the same keys. Every element refers to these brushes with DynamicResource,
        so replacing a brush in $psform.Resources recolours the open window at once.

        The first call keeps the dark brushes, so that a later switch back to dark can restore them.
        Dark shows logo-light.png (gold), light shows logo.png (blue). Each logo is downloaded once.

    .PARAMETER Theme
        Dark or Light.

    .EXAMPLE
        Set-AppTheme -Theme (Get-WindowsAppTheme)
    #>
    param (
        [Parameter(Mandatory)]
        [ValidateSet("Dark", "Light")]
        [string]$Theme
    )

    # A MainWindow.xaml from before the light theme has no LightPalette: it keeps its dark brushes
    $lightPalette = $psform.Resources["LightPalette"]
    if ($lightPalette -is [System.Windows.ResourceDictionary]) {
        if (-not $script:DarkPalette) {
            $script:DarkPalette = @{}
            foreach ($key in @($lightPalette.Keys)) {
                $script:DarkPalette[$key] = $psform.Resources[$key]
            }
        }

        if ($script:AppTheme -ne $Theme) {
            $palette = if ($Theme -eq "Light") { $lightPalette } else { $script:DarkPalette }
            $resources = $psform.Resources
            # Between BeginInit and EndInit the dictionary does not notify the window about each brush,
            # so the window looks its resources up once, at EndInit, instead of once per brush
            $resources.BeginInit()
            try {
                foreach ($key in @($palette.Keys)) {
                    $resources[$key] = $palette[$key]
                }
            }
            finally {
                $resources.EndInit()
            }
        }
    }
    $script:AppTheme = $Theme

    # Logos: the title bar icon, the sidebar and the About page share one image per theme
    if (-not $script:ThemeLogos.ContainsKey($Theme)) {
        $logoFile = if ($Theme -eq "Light") { "logo.png" } else { "logo-light.png" }
        try {
            $script:ThemeLogos[$Theme] = [System.Windows.Media.Imaging.BitmapImage]::new([Uri]"https://raw.githubusercontent.com/vukilis/Windows11-Optimizer-Debloater/$branch/$logoFile")
        }
        catch {
            Write-Warning "Could not load ${logoFile}: $($_.Exception.Message)"
            $script:ThemeLogos[$Theme] = $null
        }
    }
    foreach ($name in @("wpf_Icon", "wpf_SidebarLogo", "wpf_LogoAbout")) {
        $image = Get-Variable -Name $name -ValueOnly -ErrorAction Ignore
        if ($image) { $image.Source = $script:ThemeLogos[$Theme] }
    }
}
