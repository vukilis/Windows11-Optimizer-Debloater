function Get-AvailableUpgrades {
    <#
    .SYNOPSIS
        Lists every installed package that has a newer version, from winget or Chocolatey.

    .DESCRIPTION
        winget: Get-WinGetPackage | Where-Object IsUpdateAvailable when the Microsoft.WinGet.Client module is
        installed, otherwise the table of `winget upgrade --include-unknown` (ConvertFrom-WingetUpgradeTable).
        Chocolatey: `choco outdated -r`, one "name|current|available|pinned" line per package; pinned packages are left out.
        Returns plain objects (Name, Id, Version, Available, Source, Manager), so it runs in a background task.
        Takes several seconds: call it only from a button, never at startup.

    .PARAMETER Manager
        winget or choco.

    .EXAMPLE
        Get-AvailableUpgrades -Manager winget
    #>
    param(
        [ValidateSet("winget", "choco")][string]$Manager = "winget"
    )

    $result = New-Object System.Collections.Generic.List[object]

    if ($Manager -eq "choco") {
        if (-not (Get-Command choco -ErrorAction Ignore)) {
            Write-Warning "Chocolatey is not installed: install it first (Chocolatey > Install), or pick Winget"
            return
        }
        foreach ($line in @(& choco outdated -r --ignore-unfound 2>$null)) {
            $parts = "$line".Split('|')
            if ($parts.Count -lt 3 -or -not $parts[0]) { continue }
            if ($parts.Count -ge 4 -and $parts[3] -eq 'true') { continue }
            $result.Add([PSCustomObject]@{
                Name = $parts[0]; Id = $parts[0]; Version = $parts[1]; Available = $parts[2]; Source = "chocolatey"; Manager = "choco"
            })
        }
        return $result.ToArray()
    }

    if (Get-Module -ListAvailable -Name Microsoft.WinGet.Client) {
        try {
            Import-Module Microsoft.WinGet.Client -ErrorAction Stop
            $packages = @(Get-WinGetPackage -ErrorAction Stop | Where-Object { $_.IsUpdateAvailable })
            foreach ($package in $packages) {
                $result.Add([PSCustomObject]@{
                    Name      = [string]$package.Name
                    Id        = [string]$package.Id
                    Version   = [string]$package.InstalledVersion
                    Available = [string]@($package.AvailableVersions)[0]
                    Source    = [string]$package.Source
                    Manager   = "winget"
                })
            }
            return $result.ToArray()
        } catch {
            Write-Host "Microsoft.WinGet.Client did not answer ($($_.Exception.Message)), reading winget upgrade instead" -ForegroundColor Yellow
            $result.Clear()
        }
    }

    if (-not (Get-Command winget -ErrorAction Ignore)) {
        Write-Warning "winget is not installed: repair it first (Winget > Repair)"
        return
    }

    # winget writes UTF-8: read it as UTF-8, so names keep their letters
    $encoding = [Console]::OutputEncoding
    try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch { Write-Host "Could not read winget as UTF-8: $($_.Exception.Message)" -ForegroundColor Yellow }
    $lines = @(& winget upgrade --include-unknown --accept-source-agreements --disable-interactivity 2>$null)
    try { [Console]::OutputEncoding = $encoding } catch { Write-Warning "Could not set the console encoding back: $($_.Exception.Message)" }
    return @(ConvertFrom-WingetUpgradeTable -Lines $lines)
}
