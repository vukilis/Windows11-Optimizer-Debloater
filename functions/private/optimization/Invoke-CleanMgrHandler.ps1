function Invoke-CleanMgrHandler {
    <#
    .SYNOPSIS
        Runs Disk Cleanup (cleanmgr) with the picked handlers, such as "Previous Installations", and waits for it to finish.

    .DESCRIPTION
        Marks only the picked handlers with StateFlags0777 under ...\Explorer\VolumeCaches, runs cleanmgr /sagerun:777 and
        removes the marks again. The handlers delete what Explorer and Windows protect (Windows.old, the thumbnail
        cache that Explorer holds open), which plain Remove-Item cannot.
        Give -Handler for a list of handlers, or -Exclude for every handler of this PC except those.
        Cleanmgr shows its own small progress window. Cancel ends the task but lets cleanmgr finish.
        Meant to run in a background task.

    .PARAMETER Handler
        The names of the subkeys under VolumeCaches, e.g. "Previous Installations" or "Thumbnail Cache".

    .PARAMETER Exclude
        Run every handler except these.

    .PARAMETER Name
        What the status bar calls it.

    .EXAMPLE
        Invoke-CleanMgrHandler -Handler "Previous Installations" -Name "Previous Windows (Windows.old)"

    .EXAMPLE
        Invoke-CleanMgrHandler -Exclude "DownloadsFolder", "Recycle Bin" -Name "Run Disk Cleanup"
    #>
    param (
        [string[]]$Handler,

        [string[]]$Exclude,

        [Parameter(Mandatory)]
        [string]$Name
    )

    $root = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches"
    $flag = "StateFlags0777"
    $all = @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)

    $picked = if ($Handler) {
        @($all | Where-Object { $Handler -contains $_.PSChildName })
    } else {
        @($all | Where-Object { $Exclude -notcontains $_.PSChildName })
    }
    if ($picked.Count -eq 0) {
        Write-Warning "${Name}: Disk Cleanup has no matching handler on this PC."
        return
    }

    # Only the picked handlers may carry the mark, or cleanmgr would clean more than was picked
    foreach ($key in $all) {
        if ($key.GetValueNames() -contains $flag) {
            Remove-ItemProperty -LiteralPath $key.PSPath -Name $flag -ErrorAction SilentlyContinue
        }
    }
    foreach ($key in $picked) {
        Set-RegistryValue -Path "$root\$($key.PSChildName)" -Name $flag -Type DWord -Value 2
    }

    Write-Host "> cleanmgr.exe /sagerun:777 ($(($picked | ForEach-Object { $_.PSChildName }) -join ', '))" -ForegroundColor DarkGray
    $process = $null
    try {
        $process = Start-Process -FilePath "cleanmgr.exe" -ArgumentList "/sagerun:777" -PassThru -ErrorAction Stop
    } catch {
        Write-Warning "${Name}: cleanmgr could not start ($($_.Exception.Message))."
    }

    if ($process) {
        $started = [DateTime]::Now
        while (-not $process.WaitForExit(500)) {
            Assert-TaskNotCancelled
            $elapsed = [int]([DateTime]::Now - $started).TotalSeconds
            Write-TaskProgress "${Name}: Disk Cleanup is running ($elapsed s)"
        }
        $process.Dispose()
    }

    foreach ($key in $picked) {
        Remove-ItemProperty -LiteralPath $key.PSPath -Name $flag -ErrorAction SilentlyContinue
    }
}
