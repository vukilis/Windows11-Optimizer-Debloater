function Get-DiskCleanupTargets {
    <#
    .SYNOPSIS
        Returns the items of the Disk cleanup card: what each one is and which files it measures.

    .DESCRIPTION
        One object per item, in the order the card shows them. Id matches the controls in MainWindow.xaml:
        the checkbox Clean<Id> and the size label CleanSize<Id>.
        Paths lists what Measure-DiskCleanup adds up: a folder (all files under it), a single file, or a
        folder with a Filter (only the matching files directly in it). Environment variables are expanded.
        DiskCleanup (the Disk Cleanup handlers no other item covers) has no paths: its size is not known in advance.
        Plain data, safe in a background task.

    .EXAMPLE
        Get-DiskCleanupTargets | Select-Object Id, Name
    #>

    $windir = $env:SystemRoot
    $drive = $env:SystemDrive
    if (-not $drive) { $drive = "C:" }

    # The Recycle Bin of this user on every fixed drive ($Recycle.Bin\<SID>); Clear-RecycleBin empties the same
    $recycle = @()
    $sid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
    foreach ($fixed in @([System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady })) {
        $recycle += @{ Path = (Join-Path $fixed.RootDirectory.FullName "`$Recycle.Bin\$sid") }
    }

    @(
        [PSCustomObject]@{
            Id = "Temp"; Name = "Temporary files"
            Paths = @(@{ Path = $env:TEMP }, @{ Path = (Join-Path $windir "Temp") })
        }
        [PSCustomObject]@{
            Id = "UpdateCache"; Name = "Windows Update cache"
            Paths = @(@{ Path = (Join-Path $windir "SoftwareDistribution\Download") })
        }
        [PSCustomObject]@{
            Id = "DeliveryOptimization"; Name = "Delivery Optimization cache"
            Paths = @(@{ Path = (Join-Path $windir "ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache") })
        }
        [PSCustomObject]@{
            Id = "RecycleBin"; Name = "Recycle Bin"
            Paths = $recycle
        }
        [PSCustomObject]@{
            Id = "WindowsOld"; Name = "Previous Windows (Windows.old)"
            Paths = @(@{ Path = (Join-Path $drive "Windows.old") })
        }
        [PSCustomObject]@{
            Id = "Thumbnails"; Name = "Thumbnail cache"
            Paths = @(@{ Path = (Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Explorer"); Filter = "thumbcache_*.db" })
        }
        [PSCustomObject]@{
            Id = "CrashDumps"; Name = "Crash dumps and error reports"
            Paths = @(
                @{ Path = (Join-Path $windir "MEMORY.DMP") }
                @{ Path = (Join-Path $windir "Minidump") }
                @{ Path = (Join-Path $env:LOCALAPPDATA "CrashDumps") }
                @{ Path = (Join-Path $env:ProgramData "Microsoft\Windows\WER\ReportArchive") }
                @{ Path = (Join-Path $env:ProgramData "Microsoft\Windows\WER\ReportQueue") }
            )
        }
        [PSCustomObject]@{
            Id = "DiskCleanup"; Name = "Run Disk Cleanup"
            Paths = @()
        }
    )
}
