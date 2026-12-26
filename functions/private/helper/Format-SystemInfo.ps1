function Format-SystemInfo {
    <#
    .SYNOPSIS
        Turns what Get-SystemInfo read into the plain-text summary that Copy system info puts on the clipboard.

    .DESCRIPTION
        One line per fact, the names padded so the values line up in a GitHub issue. A value that is missing
        shows as "Unknown"; a GPU or disk list that is empty shows as "None". Reads nothing itself, so a
        Pester test covers it.

    .PARAMETER Info
        The object Get-SystemInfo returns.

    .EXAMPLE
        Format-SystemInfo -Info (Get-SystemInfo)
    #>
    param(
        [Parameter(Mandatory)]
        $Info
    )

    # Invariant numbers (450.0 GB, never 450,0 GB), so every report reads the same. Format-ByteSize has no TB.
    function Format-SystemInfoSize([double]$Bytes) {
        $culture = [System.Globalization.CultureInfo]::InvariantCulture
        if ($Bytes -ge 1TB) { return ($Bytes / 1TB).ToString("0.0", $culture) + " TB" }
        return ($Bytes / 1GB).ToString("0.0", $culture) + " GB"
    }
    function Get-SystemInfoValue($Value) {
        $text = "$Value".Trim()
        if ($text) { return $text }
        return "Unknown"
    }

    $lines = New-Object System.Collections.Generic.List[string]
    $add = { param($Name, $Value) $lines.Add(("{0,-12} {1}" -f "$($Name):", $Value)) }

    & $add "Tool" (Get-SystemInfoValue $Info.Tool)
    & $add "PowerShell" (Get-SystemInfoValue $Info.PowerShell)

    $edition = (@($Info.Edition, $Info.Architecture) | Where-Object { "$_".Trim() }) -join " "
    & $add "Windows" (Get-SystemInfoValue $edition)
    $version = "$($Info.DisplayVersion)".Trim()
    if ("$($Info.Build)".Trim()) {
        if ($version) { $version += " (build $($Info.Build))" } else { $version = "build $($Info.Build)" }
    }
    & $add "Version" (Get-SystemInfoValue $version)
    & $add "Language" (Get-SystemInfoValue $Info.Language)

    $cpus = @($Info.Cpu | Where-Object { "$_".Trim() })
    if ($cpus.Count -eq 0) { & $add "CPU" "Unknown" }
    # A PC with two sockets has two processors, usually the same model
    foreach ($group in @($cpus | Group-Object)) {
        $text = $group.Name
        if ($group.Count -gt 1) { $text = "$($group.Count) x $text" }
        & $add "CPU" $text
    }

    $gpus = @($Info.Gpus | Where-Object { $_ -and "$($_.Name)".Trim() })
    if ($gpus.Count -eq 0) { & $add "GPU" "None" }
    foreach ($gpu in $gpus) {
        $text = "$($gpu.Name)".Trim()
        if ("$($gpu.DriverVersion)".Trim()) { $text += " (driver $("$($gpu.DriverVersion)".Trim()))" }
        & $add "GPU" $text
    }

    $ram = "Unknown"
    if ([double]$Info.RamBytes -gt 0) {
        # Rounded up, as on the INFO tab: the total excludes the memory the hardware reserves
        $ram = "{0} GB" -f [math]::Ceiling([double]$Info.RamBytes / 1GB)
        if ([int]$Info.RamSpeed -gt 0) { $ram += ", $($Info.RamSpeed) MT/s" }
    }
    & $add "RAM" $ram

    $disks = @($Info.Disks | Where-Object { $_ })
    if ($disks.Count -eq 0) { & $add "Disk" "None" }
    foreach ($disk in $disks) {
        $parts = @((Get-SystemInfoValue $disk.Name), (Format-SystemInfoSize $disk.Size))
        if ("$($disk.PartitionStyle)".Trim()) { $parts += "$($disk.PartitionStyle)".Trim() }
        if ("$($disk.Health)".Trim()) { $parts += "$($disk.Health)".Trim() }
        $text = $parts -join ", "
        $drives = @($disk.Drives | Where-Object { $_ } | ForEach-Object {
            "{0}: {1} free of {2}" -f $_.Letter, (Format-SystemInfoSize $_.Free), (Format-SystemInfoSize $_.Size)
        })
        if ($drives.Count -gt 0) { $text += "; " + ($drives -join "; ") }
        & $add "Disk" $text
    }

    $lines -join [Environment]::NewLine
}
