function Set-RestorePoint {
    <#
    .SYNOPSIS
        Makes sure that a Windows restore point from today exists, and returns $true or $false.

    .DESCRIPTION
        Turns System Restore on for the system drive, allows more than one restore point per day, and creates a restore
        point, unless there is one from today already. Returns $true when a restore point exists now, else $false, and
        writes nothing else to the output.

        When it fails, it tells the user itself, once, with Write-TaskWarning (the console, and the status bar when the
        task has ended). So a caller only carries on.

        It uses the SystemRestore CIM class, as Checkpoint-Computer does, because that cmdlet belongs to Windows
        PowerShell: PowerShell 7 has it only through its compatibility layer. The class also takes a time limit.
        Success is checked by the outcome: Windows can answer "done" without creating a restore point, for example when
        its limit of one per 24 hours applies.

        It can take a minute, so call it in a background task.

    .EXAMPLE
        Write-TaskProgress "Creating a restore point"
        Set-RestorePoint | Out-Null
    #>

    if (-not (Test-Administrator)) {
        Write-TaskWarning "No restore point was created: administrator rights are needed."
        return $false
    }

    $systemRestore = @{ Namespace = "root/default"; ClassName = "SystemRestore" }

    # Turn System Restore on. The drive needs its backslash (C:\). When this fails, the steps below still run, because
    # Windows can have a restore point from today.
    $enabled = $false
    try {
        $answer = Invoke-CimMethod @systemRestore -MethodName Enable -Arguments @{ Drive = "$env:SystemDrive\" } -OperationTimeoutSec 60 -ErrorAction Stop
        $enabled = ($answer.ReturnValue -eq 0)
        if (-not $enabled) { Write-Host "System Restore could not be turned on (error $($answer.ReturnValue))" -ForegroundColor Yellow }
    } catch {
        Write-Host "System Restore could not be turned on: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    # Without this value, Windows creates only one restore point per 24 hours
    $frequencyPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore"
    $exists = Get-ItemProperty -Path $frequencyPath -Name "SystemRestorePointCreationFrequency" -ErrorAction SilentlyContinue
    if ($null -eq $exists) {
        Write-Host "Changing system to allow multiple restore points per day"
        try {
            Set-ItemProperty -Path $frequencyPath -Name "SystemRestorePointCreationFrequency" -Value "0" -Type DWord -Force -ErrorAction Stop | Out-Null
        } catch {
            Write-Host "Failed to allow multiple restore points per day: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }

    # CreationTime is a WMI date string (20261124165202.053740-000), and can be missing
    $today = (Get-Date).Date
    $before = @(Get-CimInstance @systemRestore -OperationTimeoutSec 60 -ErrorAction SilentlyContinue)
    foreach ($restorePoint in $before) {
        if (-not $restorePoint.CreationTime) { continue }
        try {
            $created = [System.Management.ManagementDateTimeConverter]::ToDateTime([string]$restorePoint.CreationTime)
        } catch {
            Write-Verbose "Could not read the restore point date '$($restorePoint.CreationTime)': $($_.Exception.Message)"
            continue
        }
        if ($created.Date -eq $today) {
            Write-Host "A restore point was already created today, skipping."
            return $true
        }
    }

    $reason = ""
    try {
        # 100 = BEGIN_SYSTEM_CHANGE, 12 = MODIFY_SETTINGS
        $arguments = @{
            Description      = "System Restore Point created by Windows11-Optimizer-Debloater"
            EventType        = [uint32]100
            RestorePointType = [uint32]12
        }
        $answer = Invoke-CimMethod @systemRestore -MethodName CreateRestorePoint -Arguments $arguments -OperationTimeoutSec 180 -ErrorAction Stop
        if ($answer.ReturnValue -ne 0) { $reason = "Windows reported error $($answer.ReturnValue)" }
    } catch {
        $reason = "Windows reported an error"
        Write-Host "The restore point could not be created: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    # Look for a restore point that was not there before. It can take a moment to show up in the list.
    if (-not $reason) {
        $knownNumbers = @($before | ForEach-Object { $_.SequenceNumber })
        for ($i = 0; $i -lt 3; $i++) {
            if ($i -gt 0) { [System.Threading.Thread]::Sleep(500) }
            $new = @(Get-CimInstance @systemRestore -OperationTimeoutSec 60 -ErrorAction SilentlyContinue | Where-Object { $knownNumbers -notcontains $_.SequenceNumber })
            if ($new.Count -gt 0) {
                Write-Host "System Restore Point Created Successfully" -ForegroundColor Green
                return $true
            }
        }
        $reason = "Windows skipped it"
    }

    if (-not $enabled) { $reason = "System Restore could not be turned on" }
    Write-TaskWarning "No restore point was created: $reason."
    return $false
}
