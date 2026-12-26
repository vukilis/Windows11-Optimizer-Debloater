function Get-UpdatePauseExpiry {
    <#
    .SYNOPSIS
        Returns when the Windows Update pause ends or ended (UTC), or nothing when there is no pause date.

    .DESCRIPTION
        Reads PauseUpdatesExpiryTime, which Invoke-PauseUpdate and the Windows Settings app write. It reads only.

    .EXAMPLE
        Get-UpdatePauseExpiry
    #>

    $entry = Get-RegistryEntryValue -Path "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings" -Name "PauseUpdatesExpiryTime"
    if (-not $entry -or -not $entry.Exists) { return }

    $expiry = [DateTime]::MinValue
    $styles = [System.Globalization.DateTimeStyles]::AdjustToUniversal -bor [System.Globalization.DateTimeStyles]::AssumeUniversal
    if ([DateTime]::TryParse("$($entry.Value)", [System.Globalization.CultureInfo]::InvariantCulture, $styles, [ref]$expiry)) { return $expiry }
}
