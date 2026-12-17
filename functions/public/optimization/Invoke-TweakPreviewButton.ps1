function Invoke-TweakPreviewButton {
    <#
    .SYNOPSIS
        Opens the Preview flyout of the OPTIMIZATION tab: what Run tweaks would change, without changing anything.

    .DESCRIPTION
        Reads the ticked tweaks (Get-SelectedTweakNames), lists their changes (Get-TweakPreview) and fills
        TweakPreviewList with one title per tweak and one line per registry value, service, scheduled task,
        firewall group and script. A tweak that needs a restart says so after its title. With nothing ticked,
        it shows a notice in the status bar instead. UI thread only.

    .EXAMPLE
        Invoke-TweakPreviewButton
    #>

    $names = Get-SelectedTweakNames    # always an array, possibly empty
    if ($names.Count -eq 0) {
        Write-Host "Tick the tweaks to preview first." -ForegroundColor Yellow
        Show-TaskStatusNotice -Mode Warning -Text "Tick the tweaks to preview first."
        return
    }

    $preview = @(Get-TweakPreview -TweakNames $names)

    # Creates a TextBlock or Run whose colour and size follow the theme and the Text size slider
    $newText = {
        param([string]$Text, [string]$Brush, [string]$Size, [switch]$Run)
        if ($Run) {
            $element = New-Object System.Windows.Documents.Run($Text)
            $element.SetResourceReference([System.Windows.Documents.TextElement]::ForegroundProperty, $Brush)
            $element.SetResourceReference([System.Windows.Documents.TextElement]::FontSizeProperty, $Size)
        } else {
            $element = New-Object System.Windows.Controls.TextBlock
            $element.Text = $Text
            $element.TextWrapping = "Wrap"
            $element.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $Brush)
            $element.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, $Size)
        }
        $element
    }

    $wpf_TweakPreviewList.Children.Clear()
    $counts = @{ Registry = 0; Service = 0; ScheduledTask = 0; Firewall = 0; Script = 0 }
    $restartCount = 0

    for ($i = 0; $i -lt $preview.Count; $i++) {
        $item = $preview[$i]

        $title = & $newText -Text $item.Content -Brush "TextPrimaryBrush" -Size "FontSizeBody"
        $title.FontWeight = [System.Windows.FontWeights]::SemiBold
        $title.Margin = if ($i -eq 0) { "0,0,0,2" } else { "0,12,0,2" }
        if ($item.RequiresRestart) {
            $restartCount++
            [void]$title.Inlines.Add((& $newText -Text "  - takes effect after a restart" -Brush "TextTertiaryBrush" -Size "FontSizeCaption" -Run))
        }
        [void]$wpf_TweakPreviewList.Children.Add($title)

        if (@($item.Changes).Count -eq 0) {
            $line = & $newText -Text "Nothing listed to change." -Brush "TextTertiaryBrush" -Size "FontSizeCaption"
            $line.Margin = "12,1,0,0"
            [void]$wpf_TweakPreviewList.Children.Add($line)
            continue
        }

        foreach ($change in $item.Changes) {
            $counts[$change.Kind]++
            $label = switch ($change.Kind) {
                "Registry"      { "Registry" }
                "Service"       { "Service" }
                "ScheduledTask" { "Task" }
                "Firewall"      { "Firewall" }
                "Script"        { "Runs script" }
                default         { "$($change.Kind)" }
            }
            $line = & $newText -Text "" -Brush "TextSecondaryBrush" -Size "FontSizeCaption"
            $line.Margin = "12,1,0,0"
            [void]$line.Inlines.Add((& $newText -Text "$($label):  " -Brush "TextTertiaryBrush" -Size "FontSizeCaption" -Run))
            [void]$line.Inlines.Add((& $newText -Text $change.Text -Brush "TextSecondaryBrush" -Size "FontSizeCaption" -Run))
            $line.ToolTip = $change.Text
            [void]$wpf_TweakPreviewList.Children.Add($line)
        }
    }

    # One line that sums it up, under the flyout title
    $parts = New-Object System.Collections.Generic.List[string]
    foreach ($pair in @(@("Registry", "registry value"), @("Service", "service"), @("ScheduledTask", "scheduled task"), @("Firewall", "firewall group"), @("Script", "script"))) {
        $n = $counts[$pair[0]]
        if ($n -gt 0) {
            $word = if ($n -eq 1) { $pair[1] } else { "$($pair[1])s" }
            $parts.Add("$n $word")
        }
    }
    $tweakWord = if ($preview.Count -eq 1) { "tweak" } else { "tweaks" }
    $summary = "$($preview.Count) $tweakWord"
    if ($parts.Count -gt 0) { $summary += ": " + ($parts -join ", ") }
    $summary += "."
    if ($restartCount -gt 0) { $summary += " $restartCount take effect after a restart." }
    $wpf_TweakPreviewSummary.Text = $summary

    $wpf_TweakPreviewScroll.ScrollToTop()
    $wpf_TweakPreviewPopup.IsOpen = $true
}
