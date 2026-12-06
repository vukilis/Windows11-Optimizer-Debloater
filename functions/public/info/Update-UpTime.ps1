function Update-UpTime {
    <#
    .SYNOPSIS
        Shows how long Windows has been running, next to the PC name on the INFO tab.

    .DESCRIPTION
        Counts from $script:BootTime (the LastBootUpTime that info.ps1 reads) to now, and writes it to
        upTimeInfo as "3 days, 04:12:09", "1 day, 04:12:09" or, under a day, "04:12:09".
        Initialize-UpTime calls it once a second. UI thread only.
    #>

    if (-not $script:BootTime) {
        $wpf_upTimeInfo.Text = "Unknown"
        return
    }

    $upTime = (Get-Date) - $script:BootTime
    $clock = $upTime.ToString('hh\:mm\:ss')
    $wpf_upTimeInfo.Text = if ($upTime.Days -gt 1) {
        "$($upTime.Days) days, $clock"
    } elseif ($upTime.Days -eq 1) {
        "1 day, $clock"
    } else {
        $clock
    }
}
