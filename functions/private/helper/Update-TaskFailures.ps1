function Update-TaskFailures {
    <#
    .SYNOPSIS
        Fills the panel above the status bar with the items that failed, or hides it when there are none.
        UI thread only.

    .DESCRIPTION
        One line per item in TaskFailuresList: its name and the reason. The panel stays until Close or Retry failed
        is pressed, or another install, uninstall or debloat task starts. $script:FailedTaskItems keeps the items for
        Retry failed (Invoke-RetryFailed). Without parameters it hides the panel.

    .PARAMETER Action
        Installing, Uninstalling or Removing.

    .PARAMETER Failed
        The failed results: objects with Name, Reason and Item.

    .EXAMPLE
        Update-TaskFailures -Action Installing -Failed $failed
    #>
    param(
        [string]$Action = "",
        [object[]]$Failed = @()
    )

    # A MainWindow.xaml from before this panel has none of these controls
    $panel = Get-Variable -Name wpf_TaskFailuresPanel -ValueOnly -ErrorAction Ignore
    if (-not $panel) { return }

    $items = @($Failed | Where-Object { $_ })
    $wpf_TaskFailuresList.Children.Clear()
    if ($items.Count -eq 0) {
        $script:FailedTaskItems = $null
        $panel.Visibility = [System.Windows.Visibility]::Collapsed
        return
    }

    $script:FailedTaskItems = [PSCustomObject]@{ Action = $Action; Items = @($items | ForEach-Object { $_.Item }) }

    $verbs = @{ Installing = "installed"; Uninstalling = "uninstalled"; Removing = "removed" }
    $verb = if ($verbs.ContainsKey($Action)) { $verbs[$Action] } else { "changed" }
    $noun = if ($items.Count -eq 1) { "app" } else { "apps" }
    $wpf_TaskFailuresTitle.Text = "$($items.Count) $noun could not be $verb"

    foreach ($item in $items) {
        $line = New-Object System.Windows.Controls.TextBlock
        $line.TextWrapping = "Wrap"
        $line.Margin = "0,2,0,2"
        $line.SetResourceReference([System.Windows.Controls.TextBlock]::FontSizeProperty, "FontSizeBody")
        $line.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, "TextSecondaryBrush")

        $name = New-Object System.Windows.Documents.Run([string]$item.Name)
        $name.FontWeight = [System.Windows.FontWeights]::SemiBold
        $name.SetResourceReference([System.Windows.Documents.TextElement]::ForegroundProperty, "TextPrimaryBrush")
        $line.Inlines.Add($name)
        $line.Inlines.Add((New-Object System.Windows.Documents.Run("  $($item.Reason)")))
        $wpf_TaskFailuresList.Children.Add($line) | Out-Null
    }

    $wpf_TaskFailuresScroll.ScrollToTop()
    $panel.Visibility = [System.Windows.Visibility]::Visible
}
