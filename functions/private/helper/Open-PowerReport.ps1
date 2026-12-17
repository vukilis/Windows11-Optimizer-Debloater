function Open-PowerReport {
    <#
    .SYNOPSIS
        Opens a powercfg report in the default browser, at the end of its background task. UI thread only.

    .DESCRIPTION
        The OnComplete step of Invoke-BatteryReport and Invoke-EnergyReport. When the task wrote no report,
        or the browser cannot open it, it says so in the status bar and the console. A cancelled task
        says nothing more: the status bar already reports it.

    .PARAMETER Task
        The task object that OnComplete receives. Its Result is the path of the report, or $null.

    .PARAMETER Name
        What the status bar calls the report, e.g. "Battery report".

    .EXAMPLE
        Open-PowerReport -Task $Task -Name "Battery report"
    #>
    param (
        [Parameter(Mandatory)]
        $Task,

        [Parameter(Mandatory)]
        [string]$Name
    )

    if ($Task.Status -eq "Cancelled") { return }

    $path = $null
    if ($Task.Status -eq "Completed" -and $Task.Result -is [string]) { $path = $Task.Result }

    if (-not $path -or -not (Test-Path -LiteralPath $path)) {
        Write-Warning "${Name}: no report was written. See the console for the powercfg output."
        Show-TaskStatusNotice -Mode Failed -Text "${Name}: no report was written, see the console"
        return
    }

    try {
        Start-Process -FilePath $path -ErrorAction Stop
    } catch {
        Write-Warning "${Name}: cannot open $path ($($_.Exception.Message))."
        Show-TaskStatusNotice -Mode Warning -Text "${Name}: saved to $path, but it could not be opened"
    }
}
