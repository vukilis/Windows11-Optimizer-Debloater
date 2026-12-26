function Invoke-PackageUpgrade {
    <#
    .SYNOPSIS
        Upgrades one package from the Available upgrades list. Returns $true when the package manager reports success.

    .DESCRIPTION
        winget: winget upgrade --id <id> -e --include-unknown, from the package's own source when it has one.
        Chocolatey: choco upgrade <id> -y (exit code 0, or 3010 when Windows needs a restart).
        A failure writes a warning with the exit code. Safe to call in a background task.

    .PARAMETER Package
        An entry from Get-AvailableUpgrades (Name, Id, Source, Manager).

    .EXAMPLE
        Get-AvailableUpgrades | Select-Object -First 1 | ForEach-Object { Invoke-PackageUpgrade -Package $_ }
    #>
    param(
        [Parameter(Mandatory)][object]$Package
    )

    Write-Host "Upgrading $($Package.Name) ($($Package.Id)) to $($Package.Available)" -ForegroundColor Blue

    if ($Package.Manager -eq "choco") {
        if (-not (Get-Command choco -ErrorAction Ignore)) {
            Write-Warning "Could not upgrade $($Package.Name): Chocolatey is not installed"
            return $false
        }
        $process = Start-Process -FilePath choco -ArgumentList "upgrade $($Package.Id) -y" -NoNewWindow -Wait -PassThru
        if ($process.ExitCode -eq 0 -or $process.ExitCode -eq 3010) { return $true }
        Write-Warning "Chocolatey could not upgrade $($Package.Name) (exit code $($process.ExitCode))"
        return $false
    }

    if (-not (Get-Command winget -ErrorAction Ignore)) {
        Write-Warning "Could not upgrade $($Package.Name): winget is not installed"
        return $false
    }
    $arguments = "upgrade --id `"$($Package.Id)`" -e --include-unknown --accept-source-agreements --accept-package-agreements --disable-interactivity --silent"
    if ($Package.Source) { $arguments += " --source `"$($Package.Source)`"" }
    $process = Start-Process -FilePath winget -ArgumentList $arguments -NoNewWindow -Wait -PassThru
    if ($process.ExitCode -eq 0) { return $true }
    Write-Warning ("winget could not upgrade {0} (exit code 0x{1:X8})" -f $Package.Name, $process.ExitCode)
    return $false
}
