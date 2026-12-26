function Add-DebloatListEntry {
    <#
    .SYNOPSIS
        Adds an app to the removal list of the DEBLOAT tab (SetDebloat).

    .DESCRIPTION
        The entry is a Label whose Content is the AppX package name, as Invoke-UninstallDebloat and the config export
        read it. Its Tag holds the name to show ($script:AppxDisplayNames, from msAppxDebloat.json), and the
        AppxLabelTemplate of MainWindow.xaml shows that name above the package name. UI thread only.

    .PARAMETER Name
        The AppX package name, as in msAppxDebloat.json.

    .EXAMPLE
        Add-DebloatListEntry -Name "Microsoft.BingNews"
    #>
    param(
        [Parameter(Mandatory)][string]$Name
    )

    $label = New-Object System.Windows.Controls.Label
    $label.Content = $Name
    $label.Tag = $Name
    if ($script:AppxDisplayNames.ContainsKey($Name)) { $label.Tag = $script:AppxDisplayNames[$Name] }
    $label.ContentTemplate = $psform.TryFindResource("AppxLabelTemplate")
    $label.Margin = "0,4,0,4"
    $wpf_SetDebloat.Children.Add($label) | Out-Null
}
