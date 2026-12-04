function AddCustomLabel {
    <#
    .SYNOPSIS
        Adds a Label to a panel. Its look comes from the Label style in MainWindow.xaml.

    .DESCRIPTION
        The styling parameters are optional and override the style only when you pass them.
        Without -Margin the label gets a small vertical margin, which suits a list of entries.

    .EXAMPLE
        AddCustomLabel -content "Microsoft.BingNews" -panel $wpf_SetDebloat
    #>
    param (
        [string]$content,
        [System.Windows.Controls.Panel]$panel,
        [string]$Foreground,
        [array]$Margin,
        [int]$fontSize,
        [string]$fontWeight,
        [string]$fontFamily
    )

    $label = New-Object Windows.Controls.Label
    $label.Content = $content
    if ($PSBoundParameters.ContainsKey('Margin')) {
        $label.Margin = New-Object Windows.Thickness $Margin[0], $Margin[1], $Margin[2], $Margin[3]
    } else {
        $label.Margin = New-Object Windows.Thickness 0, 5, 0, 5
    }
    if ($PSBoundParameters.ContainsKey('Foreground')) { $label.Foreground = $Foreground }
    if ($PSBoundParameters.ContainsKey('fontSize')) { $label.FontSize = $fontSize }
    if ($PSBoundParameters.ContainsKey('fontWeight')) { $label.FontWeight = $fontWeight }
    if ($PSBoundParameters.ContainsKey('fontFamily')) { $label.FontFamily = New-Object Windows.Media.FontFamily($fontFamily) }
    $panel.Children.Add($label) | Out-Null
}
