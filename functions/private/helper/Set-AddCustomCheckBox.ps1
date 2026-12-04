function AddCustomCheckBox {
    <#
    .SYNOPSIS
        Adds a CheckBox to a panel. Its look comes from the CheckBox style in MainWindow.xaml.

    .DESCRIPTION
        The styling parameters are optional and override the style only when you pass them.

    .EXAMPLE
        AddCustomCheckBox -Id "Microsoft.BingNews" -Name "Microsoft.BingNews" -panel $wpf_GetDebloat
    #>
    param (
        [string]$Id,
        [string]$Name,
        [System.Windows.Controls.Panel]$panel,
        [string]$Foreground,
        [string]$HorizontalAlignment,
        [System.Windows.Input.Cursor]$Cursor,
        [array]$Margin,
        [int]$FontSize,
        [string]$FontFamily
    )

    $cbox = New-Object Windows.Controls.CheckBox
    $cbox.Name = $Id
    $cbox.Content = $Name
    if ($PSBoundParameters.ContainsKey('Foreground')) { $cbox.Foreground = $Foreground }
    if ($PSBoundParameters.ContainsKey('HorizontalAlignment')) { $cbox.HorizontalAlignment = $HorizontalAlignment }
    if ($PSBoundParameters.ContainsKey('Cursor')) { $cbox.Cursor = $Cursor }
    if ($PSBoundParameters.ContainsKey('Margin')) { $cbox.Margin = New-Object Windows.Thickness $Margin[0], $Margin[1], $Margin[2], $Margin[3] }
    if ($PSBoundParameters.ContainsKey('FontSize')) { $cbox.FontSize = $FontSize }
    if ($PSBoundParameters.ContainsKey('FontFamily')) { $cbox.FontFamily = New-Object Windows.Media.FontFamily("$FontFamily") }

    $panel.Children.Add($cbox) | Out-Null
}
