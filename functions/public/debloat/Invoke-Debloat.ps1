# Builds the app list of the DEBLOAT tab (GetDebloat) from msAppxDebloat.json when this file loads.
# Each CheckBox keeps the AppX package name in Content, which the other debloat functions and the config files use,
# and the name to show in Tag: AppxLabelTemplate shows that name above the package name. Sorted by the name shown.
$DblGetPanel = $psform.FindName("GetDebloat")
if ($DblGetPanel) {
    $DblGetPanel.Children.Clear()
}
$wpf_DblSelected.Content = "Selected: 0 of $($appx.Count)"

$matchingMsAppx = @(Invoke-MsAppxDebloat | Sort-Object Content)
$appxLabelTemplate = $psform.TryFindResource("AppxLabelTemplate")
foreach ($app in $matchingMsAppx) {
    $script:AppxDisplayNames[[string]$app.Name] = [string]$app.Content
    # The search box also looks in the name shown (Initialize-SearchFilter -Config), keyed by the checkbox name
    $script:AppxSearchConfig | Add-Member -NotePropertyName ([string]$app.Id) -NotePropertyValue ([PSCustomObject]@{ Content = [string]$app.Content }) -Force
}
if ($DblGetPanel) {
    foreach ($app in $matchingMsAppx) {
        $cbox = New-Object System.Windows.Controls.CheckBox
        $cbox.Name = [string]$app.Id
        $cbox.Content = [string]$app.Name
        $cbox.Tag = [string]$app.Content
        $cbox.ContentTemplate = $appxLabelTemplate
        $cbox.Margin = "0,4,0,4"
        $DblGetPanel.Children.Add($cbox) | Out-Null
    }
}
