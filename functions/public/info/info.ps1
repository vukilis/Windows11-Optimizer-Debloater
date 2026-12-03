# SYSTEM INFO
# This runs while the window loads, so every query below asks only for the properties it needs.
# Get-ComputerInfo is not used: it collects about 180 properties and takes 2+ seconds.

$osInfo = Get-CimInstance -ClassName Win32_OperatingSystem -Property Caption, OSArchitecture, Version, InstallDate
$csInfo = Get-CimInstance -ClassName Win32_ComputerSystem -Property DNSHostName, TotalPhysicalMemory

# HARDWARE INFO
$wpf_pcName.Content = "Welcome $($csInfo.DNSHostName)"

# Asking only for Name skips LoadPercentage and the clock speeds, which take about a second to compute.
$cpuInfo = @(Get-CimInstance -ClassName Win32_Processor -Property Name)
$wpf_cpuInfo.Content = if ($cpuInfo.Count -gt 0 -and $cpuInfo[0].Name) { $cpuInfo[0].Name.Trim() } else { "Unknown" }

Get-CimInstance -ClassName Win32_VideoController -Property Name | ForEach-Object { [void]$wpf_gpuInfo.Items.Add($_.Name) }

# Installed RAM is the sum of the memory modules. TotalPhysicalMemory is a fallback for VMs that
# report no modules; it excludes hardware-reserved memory, hence the rounding up.
$ramBytes = [double]0
$ramSpeed = 0
foreach ($module in @(Get-CimInstance -ClassName Win32_PhysicalMemory -Property Capacity, ConfiguredClockSpeed)) {
    $ramBytes += [double]$module.Capacity
    if ($ramSpeed -eq 0 -and $module.ConfiguredClockSpeed) { $ramSpeed = $module.ConfiguredClockSpeed }
}
if ($ramBytes -eq 0) { $ramBytes = [double]$csInfo.TotalPhysicalMemory }
$ramText = "{0}GB" -f [math]::Ceiling($ramBytes / 1GB)
# Virtual machines usually report a speed of 0, so the speed is shown only when it is known.
if ($ramSpeed -gt 0) { $ramText += " $($ramSpeed)MT/s" }
$wpf_ramInfo.Content = $ramText

$mbInfo = Get-CimInstance -ClassName Win32_BaseBoard -Property Product
$wpf_mbInfo.Content = if ($mbInfo -and $mbInfo.Product) { $mbInfo.Product } else { "Unknown" }

# OS INFO
$wpf_osInfo.Content = "$($osInfo.Caption.Trim()) $($osInfo.OSArchitecture)"

$displayVersion = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name DisplayVersion).DisplayVersion
$wpf_verInfo.Content = "Version $displayVersion ($($osInfo.Version))"

$wpf_installTimeInfo.Content = $osInfo.InstallDate.ToString('dd-MMM-yyyy HH:mm')

# Filtering on the Windows ApplicationID in the query is several times faster than
# reading every licensing product and filtering by name afterwards.
$windowsAppId = "55c92734-d682-4d71-983e-d6ec3f16059f"
$licenceInfo = @(Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='$windowsAppId' AND PartialProductKey IS NOT NULL" -Property LicenseStatus)
$wpf_licenceInfo.Content = if (@($licenceInfo | Where-Object { $_.LicenseStatus -eq 1 }).Count -gt 0) { "Active" } else { "Not Active" }

# DISK INFO
# The CIM classes behind Get-Disk and Get-Volume are queried directly, which skips loading the
# Storage module (about a second). The results are kept, so selecting a disk does not query again.
$storageNamespace = "root/Microsoft/Windows/Storage"

$script:DiskDetails = @(Get-CimInstance -Namespace $storageNamespace -ClassName MSFT_Disk -Property Number, FriendlyName, HealthStatus, PartitionStyle | Sort-Object Number)
foreach ($disk in $script:DiskDetails) { [void]$wpf_diskNameInfo.Items.Add($disk.FriendlyName) }
function Get-DiskInfo {
    $index = $wpf_diskNameInfo.SelectedIndex
    if ($index -lt 0 -or $index -ge $script:DiskDetails.Count) { return }
    $disk = $script:DiskDetails[$index]

    # MSFT_Disk returns numbers; these are the names Get-Disk shows for them.
    $healthNames = @{ 0 = "Healthy"; 1 = "Warning"; 2 = "Unhealthy"; 5 = "Unknown" }
    $styleNames = @{ 0 = "RAW"; 1 = "MBR"; 2 = "GPT" }
    $health = $healthNames[[int]$disk.HealthStatus]
    $style = $styleNames[[int]$disk.PartitionStyle]

    $wpf_diskStatus.Content = if ($health) { $health } else { $disk.HealthStatus }
    $wpf_diskStyle.Content = if ($style) { $style } else { $disk.PartitionStyle }
}

$script:VolumeDetails = @(Get-CimInstance -Namespace $storageNamespace -ClassName MSFT_Volume -Property DriveLetter, Size, SizeRemaining | Where-Object { $_.DriveLetter } | Sort-Object DriveLetter)
foreach ($volume in $script:VolumeDetails) { [void]$wpf_diskName.Items.Add($volume.DriveLetter) }
function Get-DiskSize {
    $index = $wpf_diskName.SelectedIndex
    if ($index -lt 0 -or $index -ge $script:VolumeDetails.Count) { return }
    $volume = $script:VolumeDetails[$index]

    $maxSizeGB = $volume.Size / 1GB
    $freeSizeGB = $volume.SizeRemaining / 1GB
    $wpf_diskMaxSize.Content = if ($maxSizeGB -ge 1000) {
        "{0}TB" -f [math]::Round($maxSizeGB / 1024)
    } else {
        "{0}GB" -f [math]::Round($maxSizeGB)
    }
    $wpf_diskFreeSize.Content = if ($freeSizeGB -ge 1000) {
        "{0:N1}TB" -f ($freeSizeGB / 1024)
    } else {
        "{0:N1}GB" -f ($freeSizeGB)
    }
}
