function Invoke-EnergyReport {
    <#
    .SYNOPSIS
        Writes the Windows energy report (powercfg /energy) to %TEMP% and opens it in the browser.

    .DESCRIPTION
        The Energy report button on the INFO tab. powercfg watches the PC for -Duration seconds, then
        lists the settings, drivers and apps that waste power or keep the PC from sleeping. It runs in a
        background task (Invoke-PowercfgReport): the status bar counts down the seconds, and Cancel
        stops powercfg. It needs administrator rights.

        powercfg ends with a non-zero exit code when the report lists errors or warnings. The report is
        still written, so the task counts the report file, not the exit code.

    .PARAMETER Duration
        How many seconds powercfg watches the PC. 60 is the powercfg default.

    .EXAMPLE
        Invoke-EnergyReport
    #>
    param (
        [ValidateRange(5, 300)]
        [int]$Duration = 60
    )

    $path = Join-Path $env:TEMP "win11deb-energy-report.html"
    Start-BackgroundTask -Name "Energy report" -ArgumentList @{ Path = $path; Duration = $Duration } -ScriptBlock {
        param($Path, $Duration)
        Write-Host "The energy report watches the PC for $Duration seconds. Leave it idle until it has finished." -ForegroundColor DarkGray
        Invoke-PowercfgReport -Arguments "/energy", "/duration", "$Duration" -Path $Path -Name "Energy report" -Seconds $Duration -TraceSession "Power Efficiency Diagnostic Logger"
    } -OnComplete {
        param($Task)
        Open-PowerReport -Task $Task -Name "Energy report"
    } | Out-Null
}
