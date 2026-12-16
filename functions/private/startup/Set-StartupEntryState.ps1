function Set-StartupEntryState {
    <#
    .SYNOPSIS
        Turns a startup entry (see Get-StartupEntries) on or off.

    .DESCRIPTION
        A Run key value or a Startup folder file is switched in its StartupApproved key, as Task Manager does: 02 and
        eleven zero bytes for on, 03, three zero bytes and the time it was turned off for off. The entry itself is
        not changed or deleted.
        A scheduled task is enabled or disabled.
        Writes a warning and returns $false when the change fails, and returns $true when it worked.
        Plain data in, no controls: it runs in a background task.

    .PARAMETER Kind
        Registry, Folder or Task.

    .PARAMETER Name
        The name shown in the window, for the console messages.

    .PARAMETER ApprovedPath
        Registry and Folder: the StartupApproved key.

    .PARAMETER ApprovedName
        Registry and Folder: the value name in that key.

    .PARAMETER TaskPath
        Task: the folder of the task, as "\" or "\Vendor\".

    .PARAMETER TaskName
        Task: the name of the task.

    .PARAMETER Enable
        $true to turn the entry on, $false to turn it off.

    .EXAMPLE
        Set-StartupEntryState -Kind Registry -Name OneDrive -ApprovedPath "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run" -ApprovedName OneDrive -Enable $false
    #>
    param(
        [Parameter(Mandatory)][ValidateSet("Registry", "Folder", "Task")][string]$Kind,
        [string]$Name,
        [string]$ApprovedPath,
        [string]$ApprovedName,
        [string]$TaskPath,
        [string]$TaskName,
        [bool]$Enable
    )

    $stateText = if ($Enable) { "on" } else { "off" }

    if ($Kind -eq "Task") {
        try {
            if ($Enable) {
                Enable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null
            } else {
                Disable-ScheduledTask -TaskPath $TaskPath -TaskName $TaskName -ErrorAction Stop | Out-Null
            }
            Write-Host "Startup: turned $stateText the scheduled task $TaskPath$TaskName"
            return $true
        } catch {
            Write-Warning "Could not turn $stateText the scheduled task $TaskPath$TaskName : $($_.Exception.Message)"
            return $false
        }
    }

    $bytes = New-Object byte[] 12
    if ($Enable) {
        $bytes[0] = 2
    } else {
        $bytes[0] = 3
        $time = [BitConverter]::GetBytes([DateTime]::Now.ToFileTime())
        [Array]::Copy($time, 0, $bytes, 4, 8)
    }

    try {
        if (-not (Test-Path -Path $ApprovedPath)) {
            New-Item -Path $ApprovedPath -Force -ErrorAction Stop | Out-Null
        }
        New-ItemProperty -Path $ApprovedPath -Name $ApprovedName -PropertyType Binary -Value $bytes -Force -ErrorAction Stop | Out-Null
        Write-Host "Startup: turned $stateText $Name ($ApprovedPath\$ApprovedName)"
        return $true
    } catch {
        Write-Warning "Could not turn $stateText $Name ($ApprovedPath\$ApprovedName): $($_.Exception.Message)"
        return $false
    }
}
