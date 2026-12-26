function Set-TweakPartialMark {
    <#
    .SYNOPSIS
        Shows or removes the "Partly applied" mark after the label of a tweak checkbox. UI thread only.

    .DESCRIPTION
        The mark is a label template of MainWindow.xaml (PartialLabelTemplate, or PartialRestartLabelTemplate for a
        tweak with the restart icon), which shows the text in the checkbox's Tag. The Content of the checkbox stays the
        label text, which the search box and the code read.

    .PARAMETER Names
        tweaks.json keys. Names without a checkbox are skipped. Default: every tweak.

    .PARAMETER Text
        The text of the mark, such as "Partly applied: 12 of 33". Empty removes the mark.

    .EXAMPLE
        Set-TweakPartialMark -Names "DblTelemetry" -Text "Partly applied: 12 of 33"

    .EXAMPLE
        Set-TweakPartialMark     # removes every mark
    #>
    param(
        [string[]]$Names = @($sync.configs.tweaks.PSObject.Properties.Name),
        [string]$Text = ""
    )

    foreach ($name in $Names) {
        $checkBox = $psform.FindName($name)
        if ($checkBox -isnot [System.Windows.Controls.CheckBox]) { continue }
        if (-not $Text -and -not $checkBox.Tag) { continue }

        $tweak = $sync.configs.tweaks.$name
        $restart = ($tweak.PSObject.Properties.Name -contains 'RequiresRestart' -and $tweak.RequiresRestart -eq $true)
        $key = ""
        if ($Text) {
            $key = if ($restart) { "PartialRestartLabelTemplate" } else { "PartialLabelTemplate" }
        } elseif ($restart) {
            $key = "RestartLabelTemplate"
        }

        $template = $null
        if ($key) { $template = $psform.TryFindResource($key) }
        if ($template) {
            $checkBox.ContentTemplate = $template
        } elseif (-not $key) {
            $checkBox.ClearValue([System.Windows.Controls.ContentControl]::ContentTemplateProperty)
        }
        $checkBox.Tag = if ($Text) { $Text } else { $null }
    }
}
