function Invoke-RepairWindows {
    <#
    .SYNOPSIS
        Repairs Windows system files with DISM and SFC, and optionally scans the system drive.

    .DESCRIPTION
        Runs, one after the other:
          1. DISM /Online /Cleanup-Image /RestoreHealth (repairs the component store that SFC copies from)
          2. sfc /scannow (repairs the protected system files)
          3. chkdsk <system drive> /scan (online scan, only with -CheckDisk)
        Each step reports its progress in the status bar, and Cancel stops the task between steps.
        DISM can take 10 to 30 minutes. Meant to run in a background task.

    .PARAMETER CheckDisk
        Also runs chkdsk /scan on the system drive. It only scans online and does not schedule a repair
        at restart.

    .EXAMPLE
        Start-BackgroundTask -Name "Repair Windows" -ScriptBlock { Invoke-RepairWindows -CheckDisk }
    #>
    param (
        [switch]$CheckDisk
    )

    $drive = $env:SystemDrive
    if (-not $drive) { $drive = "C:" }

    $steps = @(
        @{ Name = "Repairing the component store (DISM)"; File = "dism.exe"; Arguments = @("/Online", "/Cleanup-Image", "/RestoreHealth") }
        @{ Name = "Checking system files (SFC)"; File = "sfc.exe"; Arguments = @("/scannow") }
    )
    if ($CheckDisk) {
        $steps += @{ Name = "Scanning drive $drive (chkdsk)"; File = "chkdsk.exe"; Arguments = @($drive, "/scan") }
    }

    $results = @()
    for ($i = 0; $i -lt $steps.Count; $i++) {
        $step = $steps[$i]
        Assert-TaskNotCancelled
        Write-TaskProgress $step.Name -Step ($i + 1) -Total $steps.Count
        Write-Host ""
        Write-Host "$($i + 1). $($step.Name)..." -ForegroundColor Yellow
        Write-Host "> $($step.File) $($step.Arguments -join ' ')" -ForegroundColor DarkGray

        # Native output goes to the console line by line, not to the task result. sfc writes UTF-16,
        # which shows up with NUL characters between the letters when it is read as a stream.
        & $step.File @($step.Arguments) 2>&1 | ForEach-Object {
            $line = ("$_" -replace "`0", "").TrimEnd()
            if ($line) { Write-Host $line }
        }
        $exitCode = $LASTEXITCODE

        if ($exitCode -eq 0) {
            Write-Host "$($step.Name): done." -ForegroundColor Green
        } elseif ($exitCode -eq 3010) {
            Write-Host "$($step.Name): done, restart needed." -ForegroundColor Yellow
            Request-Restart -Reason "Repair Windows ($($step.Name))"
        } else {
            Write-Warning "$($step.Name) ended with exit code $exitCode. See the output above."
        }
        $results += [PSCustomObject]@{ Step = $step.Name; ExitCode = $exitCode }
    }

    Write-Host ""
    Write-Host "Repair complete. Restart the computer to finish any repairs." -ForegroundColor Green
    Write-Host "Logs: $env:windir\Logs\DISM\dism.log and $env:windir\Logs\CBS\CBS.log" -ForegroundColor DarkGray

    Art -artN "
===============================================
--      Windows repair has finished          --
===============================================
" -ch DarkGreen

    [PSCustomObject]@{ Steps = $results }
}
