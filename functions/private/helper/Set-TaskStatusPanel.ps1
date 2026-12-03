function Set-TaskStatusPanel {
    <#
    .SYNOPSIS
        Updates the task status bar at the bottom of the window. UI thread only.

    .PARAMETER Text
        The status line.

    .PARAMETER Percent
        Progress from 0 to 100, or -1 when unknown (the bar then shows that the task is busy).

    .PARAMETER Mode
        Running, Cancelling, Completed, Warning, Failed or Hidden.

    .EXAMPLE
        Set-TaskStatusPanel -Mode Running -Percent 40 -Text "Install applications: Installing Git (3 of 7)"
    #>
    param (
        [string]$Text = "",

        [int]$Percent = -1,

        [ValidateSet("Running", "Cancelling", "Completed", "Warning", "Failed", "Hidden")]
        [string]$Mode = "Running"
    )

    # A MainWindow.xaml from before the status bar existed has none of these controls
    $panel = Get-Variable -Name wpf_TaskStatusPanel -ValueOnly -ErrorAction Ignore
    $statusText = Get-Variable -Name wpf_TaskStatusText -ValueOnly -ErrorAction Ignore
    $progressBar = Get-Variable -Name wpf_TaskProgressBar -ValueOnly -ErrorAction Ignore
    $cancelButton = Get-Variable -Name wpf_TaskCancelButton -ValueOnly -ErrorAction Ignore
    if (-not ($panel -and $statusText -and $progressBar -and $cancelButton)) { return }

    if ($Mode -eq "Hidden") {
        $panel.Visibility = [System.Windows.Visibility]::Collapsed
        return
    }

    $colors = @{
        Running    = "#a69f6c"
        Cancelling = "#FFF4AB51"
        Completed  = "#7CC47F"
        Warning    = "#fac664"
        Failed     = "#FF7070"
    }

    $panel.Visibility = [System.Windows.Visibility]::Visible
    $statusText.Text = $Text
    $statusText.ToolTip = $Text
    $statusText.Foreground = $colors[$Mode]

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
