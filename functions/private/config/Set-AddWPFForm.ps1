$global:FeatureControls = @{}

foreach ($featureName in $sync.configs.feature.PSObject.Properties.Name) {
    $feature = $sync.configs.feature.$featureName

    if (-not $feature.Category) { continue }

    $parentPanel = $psform.FindName($feature.Category)
    if (-not $parentPanel) {
        # Write-Warning "Category '$($feature.Category)' not found in XAML"
        continue
    }

    switch ($feature.Type) {
        "CheckBox" {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.Name = $featureName
            $cb.Content = $feature.Content
            $cb.ToolTip = $feature.Description
            # Look comes from the CheckBox style in MainWindow.xaml

            $global:FeatureControls[$featureName] = $cb

            $parentPanel.Children.Add($cb) | Out-Null
        }
        "Button" {
            $btn = New-Object System.Windows.Controls.Button
            $btn.Name = $featureName
            $btn.Content = $feature.Content
            $btn.ToolTip = $feature.Description
            $btn.Margin = "0,12,0,0"
            $btn.HorizontalAlignment = "Left"

            # AccentButtonStyle needs a MainWindow.xaml with the refreshed design; fall back to ButtonStyle
            $style = $psform.TryFindResource("AccentButtonStyle")
            if (-not $style) { $style = $psform.TryFindResource("ButtonStyle") }
            if ($style) {
                $btn.Style = $style
            }

            $btn.Add_Click({
                Invoke-FeatureInstall
            })

            $parentPanel.Children.Add($btn) | Out-Null
        }
    }   
}

