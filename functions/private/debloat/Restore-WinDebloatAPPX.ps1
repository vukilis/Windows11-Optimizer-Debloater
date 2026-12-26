function Restore-WinDebloatAPPX {
    <#
    .SYNOPSIS
        Brings back one app that was removed on the DEBLOAT tab. Returns $true when it is back.

    .DESCRIPTION
        When the package files are still on the PC (Manifest from Get-RemovedAppx), registers them again for the
        current user: Add-AppxPackage -Register <manifest> -DisableDevelopmentMode, in Windows PowerShell.
        When that is not possible or fails, and the app has a Microsoft Store id, installs it with
        winget install --source msstore. Writes a warning when neither works. Safe to call in a background task.

    .PARAMETER App
        An entry from Get-RemovedAppx (Name, StoreId, Manifest).

    .EXAMPLE
        Get-RemovedAppx | Where-Object Name -eq "Microsoft.WindowsCalculator" | ForEach-Object { Restore-WinDebloatAPPX -App $_ }
    #>
    param(
        [Parameter(Mandatory)][object]$App
    )

    if ($App.Manifest) {
        Write-Host "Registering $($App.Name) again from $($App.Manifest)"
        $manifest = ([string]$App.Manifest).Replace("'", "''")
        $output = Invoke-WindowsPowerShell -Script "try { Add-AppxPackage -Register '$manifest' -DisableDevelopmentMode -ErrorAction Stop; 'OK' } catch { 'ERROR: ' + `$_.Exception.Message }"
        if ($output -match '(^|\n)OK\s*$') {
            Write-Host "Restored $($App.Name)" -ForegroundColor Green
            return $true
        }
        Write-Host "Could not register $($App.Name) again: $($output -replace '^ERROR: ', '')" -ForegroundColor Yellow
    }

    if ($App.StoreId) {
        if (-not (Get-Command winget -ErrorAction Ignore)) {
            Write-Warning "Could not restore $($App.Name): winget is not installed (Install apps > Winget > Repair)"
            return $false
        }
        Write-Host "Installing $($App.Name) from the Microsoft Store ($($App.StoreId))"
        $process = Start-Process -FilePath winget -ArgumentList "install --id $($App.StoreId) --source msstore -e --accept-source-agreements --accept-package-agreements --disable-interactivity --silent" -NoNewWindow -Wait -PassThru
        if ($process.ExitCode -eq 0) {
            Write-Host "Restored $($App.Name)" -ForegroundColor Green
            return $true
        }
        Write-Warning ("Could not install {0} from the Microsoft Store (winget exit code 0x{1:X8})" -f $App.Name, $process.ExitCode)
        return $false
    }

    Write-Warning "Could not restore $($App.Name): its files are gone from this PC and it has no Microsoft Store id"
    return $false
}
