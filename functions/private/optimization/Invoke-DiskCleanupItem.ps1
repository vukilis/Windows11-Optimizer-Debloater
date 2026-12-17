function Invoke-DiskCleanupItem {
    <#
    .SYNOPSIS
        Cleans one item of the Disk cleanup card.

    .DESCRIPTION
        - Temp, CrashDumps: deletes the files (Clear-DiskCleanupFolder); files in use are skipped.
        - UpdateCache: stops the Windows Update and BITS services, empties SoftwareDistribution\Download, then starts
          again the services that were running.
        - DeliveryOptimization: Delete-DeliveryOptimizationCache, or the cache folder when that cmdlet is missing.
        - RecycleBin: Clear-RecycleBin.
        - WindowsOld, Thumbnails: the Disk Cleanup handlers "Previous Installations" and "Thumbnail Cache"
          (Invoke-CleanMgrHandler).
        - DiskCleanup: every other Disk Cleanup handler (Update Cleanup, Windows upgrade and setup logs, old ChkDsk
          files, D3D shader cache, Defender, ...). Left out: the handlers the other items run, and those that delete
          user files or recovery data (DownloadsFolder, User file versions, Windows ESD installation files).
        Meant to run in a background task.

    .PARAMETER Id
        The Id of the item, as Get-DiskCleanupTargets returns it.

    .EXAMPLE
        Invoke-DiskCleanupItem -Id Temp
    #>
    param (
        [Parameter(Mandatory)]
        [ValidateSet("Temp", "UpdateCache", "DeliveryOptimization", "RecycleBin", "WindowsOld", "Thumbnails", "CrashDumps", "DiskCleanup")]
        [string]$Id
    )

    $target = @(Get-DiskCleanupTargets | Where-Object { $_.Id -eq $Id })[0]
    Write-Host ""
    Write-Host "Cleaning: $($target.Name)..." -ForegroundColor Yellow

    switch ($Id) {
        { $_ -in "Temp", "CrashDumps" } {
            foreach ($item in $target.Paths) {
                $filter = if ($item.ContainsKey("Filter")) { $item.Filter } else { $null }
                Clear-DiskCleanupFolder -Path $item.Path -Filter $filter | Out-Null
            }
        }
        "UpdateCache" {
            $services = @("wuauserv", "bits")
            $running = @($services | Where-Object { (Get-Service -Name $_ -ErrorAction SilentlyContinue).Status -eq "Running" })
            foreach ($name in $running) {
                try { Stop-Service -Name $name -Force -ErrorAction Stop } catch {
                    Write-Warning "Cannot stop the $name service: $($_.Exception.Message)"
                }
            }
            Clear-DiskCleanupFolder -Path $target.Paths[0].Path | Out-Null
            foreach ($name in $running) {
                try { Start-Service -Name $name -ErrorAction Stop } catch {
                    Write-Warning "Cannot start the $name service again: $($_.Exception.Message)"
                }
            }
        }
        "DeliveryOptimization" {
            if (Get-Command -Name Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) {
                try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop } catch {
                    Write-Warning "Delete-DeliveryOptimizationCache failed ($($_.Exception.Message)); deleting the cache folder instead."
                    Clear-DiskCleanupFolder -Path $target.Paths[0].Path | Out-Null
                }
            } else {
                Clear-DiskCleanupFolder -Path $target.Paths[0].Path | Out-Null
            }
        }
        "RecycleBin" {
            # An empty bin makes Clear-RecycleBin report an error on some Windows versions: nothing to do then
            try { Clear-RecycleBin -Force -ErrorAction Stop } catch {
                Write-Host "Recycle Bin: $($_.Exception.Message)" -ForegroundColor DarkGray
            }
        }
        "WindowsOld" {
            Invoke-CleanMgrHandler -Handler "Previous Installations" -Name $target.Name
        }
        "Thumbnails" {
            Invoke-CleanMgrHandler -Handler "Thumbnail Cache" -Name $target.Name
        }
        "DiskCleanup" {
            $exclude = @(
                # Cleaned by the other items of the card
                "Temporary Files", "Recycle Bin", "Previous Installations", "Thumbnail Cache", "Delivery Optimization Files",
                "Windows Error Reporting Files", "System error memory dump files", "System error minidump files"
                # User files and recovery data: never
                "DownloadsFolder", "User file versions", "Windows ESD installation files"
            )
            Invoke-CleanMgrHandler -Exclude $exclude -Name $target.Name
        }
    }
}
