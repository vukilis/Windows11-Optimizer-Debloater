function Invoke-PowercfgReport {
    <#
    .SYNOPSIS
        Runs powercfg to write an HTML report and returns the path of the report, or $null when none was written.

    .DESCRIPTION
        Starts powercfg.exe with the given arguments plus /output <Path>, and waits for it to end. While it runs, the
        status bar counts the seconds (Write-TaskProgress), and Cancel ends powercfg and the task
        (Assert-TaskNotCancelled).

        Any old report at Path is deleted first, so a file at Path afterwards is the new report. That file is what
        counts as success, not the exit code: powercfg /energy ends with a non-zero code when it finds problems, but
        still writes the report.

        Meant to run in a background task.

    .PARAMETER Arguments
        The powercfg arguments before /output, e.g. "/batteryreport" or "/energy", "/duration", "60".

    .PARAMETER Path
        Where powercfg writes the HTML report.

    .PARAMETER Name
        What the status bar and console call the report, e.g. "Energy report".

    .PARAMETER Seconds
        How long powercfg is expected to run. With it, the status bar counts the seconds;
        without it, the status bar shows that the task is busy.

    .PARAMETER TraceSession
        The ETW session powercfg traces with, if any. When Cancel ends powercfg, the session keeps running and the next
        run fails ("The ETW session is already in use"), so it is stopped too (logman stop <name> -ets).

    .EXAMPLE
        Invoke-PowercfgReport -Arguments "/energy", "/duration", "60" -Path "$env:TEMP\energy.html" -Name "Energy report" -Seconds 60 -TraceSession "Power Efficiency Diagnostic Logger"
    #>
    param (
        [Parameter(Mandatory)]
        [string[]]$Arguments,

        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Name,

        [int]$Seconds = 0,

        [string]$TraceSession
    )

    if (Test-Path -LiteralPath $Path) {
        try {
            Remove-Item -LiteralPath $Path -Force -ErrorAction Stop
        } catch {
            Write-Warning "${Name}: cannot replace the old report $Path ($($_.Exception.Message))."
            return $null
        }
    }

    $argumentText = (@($Arguments) + @("/output", "`"$Path`"")) -join " "
    Write-Host "$Name..." -ForegroundColor Yellow
    Write-Host "> powercfg.exe $argumentText" -ForegroundColor DarkGray

    $startInfo = New-Object System.Diagnostics.ProcessStartInfo
    $startInfo.FileName = "powercfg.exe"
    $startInfo.Arguments = $argumentText
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true

    try {
        $process = [System.Diagnostics.Process]::Start($startInfo)
    } catch {
        Write-Warning "${Name}: powercfg could not start ($($_.Exception.Message))."
        return $null
    }

    # Read the output while powercfg runs, so a full output pipe cannot block it
    $outputReader = $process.StandardOutput.ReadToEndAsync()
    $errorReader = $process.StandardError.ReadToEndAsync()

    $started = [DateTime]::Now
    $context = Get-BackgroundTaskContext
    try {
        while (-not $process.WaitForExit(500)) {
            if ($context -and $context.CancelRequested) {
                # Stop powercfg and its trace before the task ends, so they do not keep running in the background
                Stop-PowercfgProcess -Process $process -TraceSession $TraceSession
                Assert-TaskNotCancelled
            }
            $elapsed = [int][math]::Floor(([DateTime]::Now - $started).TotalSeconds)
            if ($Seconds -gt 0 -and $elapsed -lt $Seconds) {
                Write-TaskProgress "${Name}: watching power use, seconds" -Step ($elapsed + 1) -Total $Seconds
            } else {
                Write-TaskProgress "${Name}: writing the report"
            }
        }
    } finally {
        # A second press of Cancel stops the task at once, inside the loop above
        if (-not $process.HasExited) { Stop-PowercfgProcess -Process $process -TraceSession $TraceSession }
    }
    $process.WaitForExit()

    foreach ($line in (($outputReader.Result + "`n" + $errorReader.Result) -split "`r?`n")) {
        $line = $line.TrimEnd()
        if ($line) { Write-Host $line }
    }
    $exitCode = $process.ExitCode
    $process.Dispose()

    if (Test-Path -LiteralPath $Path) {
        Write-Host "${Name}: saved to $Path" -ForegroundColor Green
        return $Path
    }

    Write-Warning "${Name}: powercfg wrote no report (exit code $exitCode). See the output above."
    return $null
}
