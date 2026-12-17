function Invoke-BatteryReport {
    <#
    .SYNOPSIS
        Writes the Windows battery report (powercfg /batteryreport) to %TEMP% and opens it in the browser.

    .DESCRIPTION
        The Battery report button on the INFO tab, which shows only on a PC with a battery (info.ps1).
        powercfg runs in a background task (Invoke-PowercfgReport) and takes a few seconds. The report
        shows the battery's design and full charge capacity, its wear, and its recent use.

    .EXAMPLE
        Invoke-BatteryReport
    #>

    $path = Join-Path $env:TEMP "win11deb-battery-report.html"
    Start-BackgroundTask -Name "Battery report" -ArgumentList @{ Path = $path } -ScriptBlock {
        param($Path)
        Write-TaskProgress "Writing the battery report"
        Invoke-PowercfgReport -Arguments "/batteryreport" -Path $Path -Name "Battery report"
    } -OnComplete {
        param($Task)
        Open-PowerReport -Task $Task -Name "Battery report"
    } | Out-Null
}
