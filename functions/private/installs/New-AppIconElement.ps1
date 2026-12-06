function New-AppIconElement {
    <#
    .SYNOPSIS
        Returns the icon element of an app card on the INSTALL tab: an image, or the first letter of the app name.

    .DESCRIPTION
        The card template (AppCardStyle in MainWindow.xaml) shows the element in its CheckBox's Tag at 20x20.
        The letter is a ContentControl with the AppIconLetter style, whose colours follow the theme. A name with no
        letter or digit shows "?". UI thread only.

    .PARAMETER Source
        The image, from Get-AppIcon or a downloaded favicon.

    .PARAMETER Name
        The app name, for the letter.

    .EXAMPLE
        $checkBox.Tag = New-AppIconElement -Name "Lazygit"
    #>
    param (
        [Parameter(Mandatory, ParameterSetName = 'Image')][System.Windows.Media.ImageSource]$Source,
        [Parameter(Mandatory, ParameterSetName = 'Letter')][string]$Name
    )

    if ($PSCmdlet.ParameterSetName -eq 'Image') {
        $image = [System.Windows.Controls.Image]::new()
        $image.Source = $Source
        return $image
    }

    $letter = "?"
    foreach ($character in $Name.ToCharArray()) {
        if ([char]::IsLetterOrDigit($character)) {
            $letter = [string][char]::ToUpperInvariant($character)
            break
        }
    }
    $element = [System.Windows.Controls.ContentControl]::new()
    $style = $psform.TryFindResource("AppIconLetter")
    if ($style) { $element.Style = $style }
    $element.Content = $letter
    return $element
}
