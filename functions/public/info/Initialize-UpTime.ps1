function Initialize-UpTime {
    <#
    .SYNOPSIS
        Shows the up time next to the PC name on the INFO tab, and keeps it counting while the window is open.

    .DESCRIPTION
        Fills in the up time with Update-UpTime, then a DispatcherTimer updates it every second.
        The timer stops when the window closes.

        Call it once, before ShowDialog() (see closure.ps1). UI thread only.
    #>

    Update-UpTime

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromSeconds(1)
    $timer.Add_Tick({ Update-UpTime })
    $timer.Start()
    $script:UpTimeTimer = $timer

    $psform.Add_Closed({ $script:UpTimeTimer.Stop() })
}
