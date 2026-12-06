function Set-AppCardIcon {
    <#
    .SYNOPSIS
        Gives an app card on the INSTALL tab its icon: the bundled one, else the favicon of the app's website, else
        the first letter of its name.

    .DESCRIPTION
        The card template (AppCardStyle in MainWindow.xaml) shows the element in the CheckBox's Tag in front of the name.
        - The bundled icon comes from Get-AppIcon (config/icons/<id>.png, embedded in win11deb.ps1). It needs no
          network request.
        - An app without one shows its letter, and WPF downloads the favicon of its link from Google's favicon service
          (BitmapImage, which downloads on its own without blocking the window). The favicon replaces the letter when it
          arrives; the letter stays when the download fails, as it does for a site Google has no icon for.
          The image ignores WPF's image cache and bypasses the HTTP cache: without that, the download never finishes on
          PowerShell 7.
          A link on a code host (github.com, gitlab.com, codeberg.org, sourceforge.net) is skipped, because its favicon
          is the host's logo, not the app's.
        $script:AppIconDownloads holds each running download, keyed by its image, so its events find the card.
        UI thread only. Initialize-AppCards calls it for each card that closure.ps1 creates.

    .PARAMETER CheckBox
        The app card.

    .PARAMETER Program
        The app's entry from applications.json (id, content and, optionally, link).

    .EXAMPLE
        Set-AppCardIcon -CheckBox $cbox -Program $program
    #>
    param (
        [Parameter(Mandatory)][System.Windows.Controls.CheckBox]$CheckBox,
        [Parameter(Mandatory)][object]$Program
    )

    $name = "$($Program.content)"
    $source = Get-AppIcon -Id $Program.id
    if ($source) {
        $CheckBox.Tag = New-AppIconElement -Source $source
        return
    }

    $CheckBox.Tag = New-AppIconElement -Name $name
    if (-not ($Program.PSObject.Properties.Name -contains 'link') -or -not $Program.link) { return }
    $uri = $null
    if (-not [Uri]::TryCreate($Program.link, [UriKind]::Absolute, [ref]$uri) -or ($uri.Scheme -ne "https" -and $uri.Scheme -ne "http")) { return }
    if ($uri.Host -match '(^|\.)(github\.com|gitlab\.com|codeberg\.org|sourceforge\.net)$') { return }

    $bitmap = $null
    try {
        $bitmap = [System.Windows.Media.Imaging.BitmapImage]::new()
        $bitmap.BeginInit()
        $bitmap.CreateOptions = [System.Windows.Media.Imaging.BitmapCreateOptions]::IgnoreImageCache
        $bitmap.UriCachePolicy = [System.Net.Cache.RequestCachePolicy]::new([System.Net.Cache.RequestCacheLevel]::BypassCache)
        $bitmap.UriSource = [Uri]"https://www.google.com/s2/favicons?sz=64&domain_url=$([Uri]::EscapeDataString($Program.link))"
        $bitmap.DecodePixelWidth = 48
        $script:AppIconDownloads[$bitmap] = [PSCustomObject]@{ CheckBox = $CheckBox; Name = $name }
        $bitmap.Add_DownloadCompleted({
            param($sender, $e)
            $download = $script:AppIconDownloads[$sender]
            $script:AppIconDownloads.Remove($sender)
            if ($download) { $download.CheckBox.Tag = New-AppIconElement -Source $sender }
        })
        $failed = {
            param($sender, $e)
            $download = $script:AppIconDownloads[$sender]
            $script:AppIconDownloads.Remove($sender)
            if ($download) { Write-Host "No favicon for $($download.Name), it shows its letter: $($e.ErrorException.Message)" -ForegroundColor DarkGray }
        }
        $bitmap.Add_DownloadFailed($failed)
        $bitmap.Add_DecodeFailed($failed)
        $bitmap.EndInit()
    } catch {
        if ($bitmap) { $script:AppIconDownloads.Remove($bitmap) }
        Write-Warning "Cannot download the favicon of ${name}: $($_.Exception.Message)"
    }
}
