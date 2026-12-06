function Get-AppIcon {
    <#
    .SYNOPSIS
        Returns the bundled icon of an app on the INSTALL tab as a frozen image, or $null if it has none.

    .DESCRIPTION
        compile.ps1 embeds config/icons/<id>.png in win11deb.ps1 as $appIcons, a map of app id -> base64 PNG, so the
        icon needs no network request. The image is decoded once and frozen.
        A PNG that does not decode gives a warning and $null, and the card shows the favicon or the letter instead.

    .PARAMETER Id
        The app's id in applications.json, such as DblInstallGit.

    .EXAMPLE
        $image.Source = Get-AppIcon -Id "DblInstallGit"
    #>
    param (
        [Parameter(Mandatory)][string]$Id
    )

    $property = $appIcons.PSObject.Properties[$Id]
    if (-not $property) { return $null }
    try {
        $stream = [System.IO.MemoryStream]::new([Convert]::FromBase64String($property.Value))
        $frame = [System.Windows.Media.Imaging.BitmapFrame]::Create($stream,
            [System.Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,
            [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $frame.Freeze()
        return $frame
    } catch {
        Write-Warning "The bundled icon of $Id does not decode: $($_.Exception.Message)"
        return $null
    }
}
