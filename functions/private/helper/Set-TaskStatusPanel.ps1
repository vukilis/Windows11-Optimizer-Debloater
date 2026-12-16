function Set-TaskStatusPanel {
    <#
    .SYNOPSIS
        Updates the task status bar at the bottom of the window. UI thread only.

    .PARAMETER Text
        The status line.

    .PARAMETER Percent
        Progress from 0 to 100, or -1 when unknown (the bar then shows that the task is busy).

    .PARAMETER Mode
        Running, Cancelling, Completed, Warning, Failed, Restart or Hidden.

        Restart shows the "Restart needed" notice, with its own text and its Restart and Later
        buttons. Hidden shows that notice instead while $script:RestartReasons holds a reason and
        Later was not pressed (Update-RestartNotice), so it stays until Windows restarts.

    .EXAMPLE
        Set-TaskStatusPanel -Mode Running -Percent 40 -Text "Install applications: Installing Git (3 of 7)"
    #>
    param (
        [string]$Text = "",

        [int]$Percent = -1,

        [ValidateSet("Running", "Cancelling", "Completed", "Warning", "Failed", "Restart", "Hidden")]
        [string]$Mode = "Running"
    )

    # A MainWindow.xaml from before the status bar existed has none of these controls
    $panel = Get-Variable -Name wpf_TaskStatusPanel -ValueOnly -ErrorAction Ignore
    $statusText = Get-Variable -Name wpf_TaskStatusText -ValueOnly -ErrorAction Ignore
    $progressBar = Get-Variable -Name wpf_TaskProgressBar -ValueOnly -ErrorAction Ignore
    $cancelButton = Get-Variable -Name wpf_TaskCancelButton -ValueOnly -ErrorAction Ignore
    if (-not ($panel -and $statusText -and $progressBar -and $cancelButton)) { return }
    $restartButton = Get-Variable -Name wpf_TaskRestartButton -ValueOnly -ErrorAction Ignore
    $laterButton = Get-Variable -Name wpf_TaskRestartLaterButton -ValueOnly -ErrorAction Ignore
    $canRestart = [bool]($restartButton -and $laterButton)

    # The "Restart needed" notice stays where the status bar would otherwise hide
    if ($Mode -eq "Hidden" -and $canRestart -and $script:RestartReasons.Count -gt 0 -and -not $script:RestartNoticeDismissed) {
        $Mode = "Restart"
    }
    if ($Mode -eq "Restart" -and -not $canRestart) { $Mode = "Hidden" }

    if ($Mode -eq "Restart") {
        if ($script:RestartArmed) {
            $Text = "Save your work, then press Confirm restart. Windows asks the open apps to close first."
        } else {
            $Text = "Restart needed to finish: " + ($script:RestartReasons -join ", ")
        }
    } else {
        $script:RestartArmed = $false
    }

    if ($canRestart) {
        $restartVisibility = if ($Mode -eq "Restart") { [System.Windows.Visibility]::Visible } else { [System.Windows.Visibility]::Collapsed }
        $restartButton.Visibility = $restartVisibility
        $laterButton.Visibility = $restartVisibility
        $restartButton.Content = if ($script:RestartArmed) { "Confirm restart" } else { "Restart" }
    }

    if ($Mode -eq "Hidden") {
        $panel.Visibility = [System.Windows.Visibility]::Collapsed
        return
    }

    # Theme brushes from MainWindow.xaml, and the dark colour for a MainWindow.xaml that lacks the brush
    $colors = @{
        Running    = @("TextSecondaryBrush", "#C8C8C8")
        Cancelling = @("AccentBrush", "#F4AB51")
        Completed  = @("SuccessBrush", "#6CCB5F")
        Warning    = @("WarningBrush", "#FCE100")
        Restart    = @("WarningBrush", "#FCE100")
        Failed     = @("CriticalTextBrush", "#FF99A4")
    }
    $brushKey = $colors[$Mode][0]

    $panel.Visibility = [System.Windows.Visibility]::Visible
    $statusText.Text = $Text
    $statusText.ToolTip = $Text
    if ($statusText.TryFindResource($brushKey)) {
        # A resource reference keeps following the theme when Windows switches between dark and light
        $statusText.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, $brushKey)
    } else {
        $statusText.Foreground = $colors[$Mode][1]
    }

    $isActive = ($Mode -eq "Running" -or $Mode -eq "Cancelling")
    if ($isActive -or $Mode -eq "Completed") {
        $progressBar.Visibility = [System.Windows.Visibility]::Visible
        $progressBar.IsIndeterminate = ($Percent -lt 0)
        if ($Percent -ge 0) { $progressBar.Value = [math]::Min(100, $Percent) }
    } else {
        $progressBar.Visibility = [System.Windows.Visibility]::Collapsed
    }

    if ($isActive) {
        $cancelButton.Visibility = [System.Windows.Visibility]::Visible
        $cancelButton.Content = if ($Mode -eq "Cancelling") { "Stop now" } else { "Cancel" }
    } else {
        $cancelButton.Visibility = [System.Windows.Visibility]::Collapsed
    }
}
