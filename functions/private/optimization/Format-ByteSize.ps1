function Format-ByteSize {
    <#
    .SYNOPSIS
        Formats a number of bytes as text, e.g. 1.4 GB, 320 MB or 0 B.

    .PARAMETER Bytes
        The size in bytes.

    .EXAMPLE
        Format-ByteSize 1536000   # 1.5 MB
    #>
    param (
        [Parameter(Mandatory, Position = 0)]
        [double]$Bytes
    )

    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    if ($Bytes -ge 1GB) { return ($Bytes / 1GB).ToString("0.0", $culture) + " GB" }
    if ($Bytes -ge 1MB) { return ($Bytes / 1MB).ToString("0", $culture) + " MB" }
    if ($Bytes -ge 1KB) { return ($Bytes / 1KB).ToString("0", $culture) + " KB" }
    return ([int64]$Bytes).ToString($culture) + " B"
}
