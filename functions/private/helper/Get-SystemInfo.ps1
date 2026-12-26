function Get-SystemInfo {
    <#
    .SYNOPSIS
        Reads the facts that Copy system info puts in a bug report, as plain data.

    .DESCRIPTION
        Returns an object with Windows (Edition, Architecture, DisplayVersion, Build), Cpu, Gpus (Name,
        DriverVersion), RamBytes, RamSpeed, Disks (Name, Size, PartitionStyle, Health, Drives of Letter, Size,
        Free), Language, PowerShell and Tool. Format-SystemInfo turns it into text.

        It reads nothing personal: no user or computer name, no serial number, no IP or MAC address.
        The queries ask only for the properties they need, so it takes a fraction of a second and can run
        on the UI thread. It reads the disks again, so the free space is current.

    .EXAMPLE
        Format-SystemInfo -Info (Get-SystemInfo)
    #>

    $osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -Property Caption, OSArchitecture
    $currentVersion = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
    $build = ""
    if ($currentVersion -and $currentVersion.PSObject.Properties.Name -contains 'CurrentBuild') {
        $build = "$($currentVersion.CurrentBuild)"
        if ($currentVersion.PSObject.Properties.Name -contains 'UBR') { $build += ".$($currentVersion.UBR)" }
    }
    $displayVersion = ""
    if ($currentVersion -and $currentVersion.PSObject.Properties.Name -contains 'DisplayVersion') { $displayVersion = "$($currentVersion.DisplayVersion)" }

    $cpu = @(Get-CimInstance -ClassName Win32_Processor -Property Name | ForEach-Object { "$($_.Name)".Trim() } | Where-Object { $_ })

    $gpus = @(Get-CimInstance -ClassName Win32_VideoController -Property Name, DriverVersion | ForEach-Object {
        [PSCustomObject]@{ Name = "$($_.Name)".Trim(); DriverVersion = "$($_.DriverVersion)".Trim() }
    })

    # Installed RAM is the sum of the modules, as on the INFO tab; TotalPhysicalMemory is the fallback for VMs
    $ramBytes = [double]0
    $ramSpeed = 0
    foreach ($module in @(Get-CimInstance -ClassName Win32_PhysicalMemory -Property Capacity, ConfiguredClockSpeed)) {
        $ramBytes += [double]$module.Capacity
        if ($ramSpeed -eq 0 -and $module.ConfiguredClockSpeed) { $ramSpeed = [int]$module.ConfiguredClockSpeed }
    }
    if ($ramBytes -eq 0) {
        $csInfo = Get-CimInstance -ClassName Win32_ComputerSystem -Property TotalPhysicalMemory
        if ($csInfo) { $ramBytes = [double]$csInfo.TotalPhysicalMemory }
    }

    # The storage classes behind Get-Disk, Get-Partition and Get-Volume, queried directly as in info.ps1.
    # The disk's FriendlyName is its model; its serial number is not read.
    $storageNamespace = "root/Microsoft/Windows/Storage"
    $healthNames = @{ 0 = "Healthy"; 1 = "Warning"; 2 = "Unhealthy"; 5 = "Unknown" }
    $styleNames = @{ 0 = "RAW"; 1 = "MBR"; 2 = "GPT" }
    $partitions = @(Get-CimInstance -Namespace $storageNamespace -ClassName MSFT_Partition -Property DiskNumber, DriveLetter | Where-Object { $_.DriveLetter })
    $volumes = @(Get-CimInstance -Namespace $storageNamespace -ClassName MSFT_Volume -Property DriveLetter, Size, SizeRemaining | Where-Object { $_.DriveLetter })
    $disks = @(Get-CimInstance -Namespace $storageNamespace -ClassName MSFT_Disk -Property Number, FriendlyName, HealthStatus, PartitionStyle, Size | Sort-Object Number | ForEach-Object {
        $number = $_.Number
        $letters = @($partitions | Where-Object { $_.DiskNumber -eq $number } | ForEach-Object { "$($_.DriveLetter)" } | Sort-Object -Unique)
        $drives = @(foreach ($letter in $letters) {
            $volume = @($volumes | Where-Object { "$($_.DriveLetter)" -eq $letter }) | Select-Object -First 1
            if ($volume) { [PSCustomObject]@{ Letter = $letter; Size = [double]$volume.Size; Free = [double]$volume.SizeRemaining } }
        })
        $health = $healthNames[[int]$_.HealthStatus]
        $style = $styleNames[[int]$_.PartitionStyle]
        [PSCustomObject]@{
            Name           = "$($_.FriendlyName)".Trim()
            Size           = [double]$_.Size
            PartitionStyle = if ($style) { $style } else { "$($_.PartitionStyle)" }
            Health         = if ($health) { $health } else { "$($_.HealthStatus)" }
            Drives         = $drives
        }
    })

    [PSCustomObject]@{
        Edition        = if ($osInfo) { "$($osInfo.Caption)".Trim() } else { "" }
        Architecture   = if ($osInfo) { "$($osInfo.OSArchitecture)".Trim() } else { "" }
        DisplayVersion = $displayVersion
        Build          = $build
        Cpu            = $cpu
        Gpus           = $gpus
        RamBytes       = $ramBytes
        RamSpeed       = $ramSpeed
        Disks          = $disks
        Language       = [System.Globalization.CultureInfo]::CurrentUICulture.Name
        PowerShell     = "$($PSVersionTable.PSVersion) ($($PSVersionTable.PSEdition))"
        Tool           = "$ScriptVersion"
    }
}
