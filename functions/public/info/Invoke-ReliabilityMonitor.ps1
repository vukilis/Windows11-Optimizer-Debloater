function Invoke-ReliabilityMonitor {
    <#
    .SYNOPSIS
        Opens the Windows Reliability Monitor (perfmon /rel).

    .EXAMPLE
        Invoke-ReliabilityMonitor
    #>

    try {
        Start-Process -FilePath "perfmon.exe" -ArgumentList "/rel" -ErrorAction Stop
    } catch {
        Write-Warning "Cannot open Reliability Monitor: $($_.Exception.Message)"
        Show-TaskStatusNotice -Mode Failed -Text "Reliability Monitor could not be opened"
    }
}
