function Stop-PowercfgProcess {
    <#
    .SYNOPSIS
        Ends a powercfg process that Invoke-PowercfgReport started, and the ETW trace it may leave running.

    .DESCRIPTION
        powercfg /energy traces in the ETW session "Power Efficiency Diagnostic Logger". When powercfg is ended,
        that session keeps running, and the next powercfg /energy fails with "The ETW session is already in use".
        With -TraceSession, the session is stopped too (logman stop <name> -ets).

    .PARAMETER Process
        The powercfg process.

    .PARAMETER TraceSession
        The name of the ETW session to stop, or empty for none.

    .EXAMPLE
        Stop-PowercfgProcess -Process $process -TraceSession "Power Efficiency Diagnostic Logger"
    #>
    param (
        [Parameter(Mandatory)]
        [System.Diagnostics.Process]$Process,

        [string]$TraceSession
    )

    if (-not $Process.HasExited) {
        try {
            $Process.Kill()
            $null = $Process.WaitForExit(5000)
        } catch {
            Write-Warning "Cannot end powercfg (process $($Process.Id)): $($_.Exception.Message)"
        }
    }

    if ($TraceSession) {
        $null = & logman.exe stop $TraceSession -ets 2>&1
        if ($LASTEXITCODE -eq 0) {
            Write-Host "Stopped the powercfg trace '$TraceSession'." -ForegroundColor DarkGray
        }
    }
}
