function Test-UpdatePauseLeftover {
    <#
    .SYNOPSIS
        Returns $true when an ended pause of an earlier version still keeps automatic updates off.

    .DESCRIPTION
        "Pause for 5 weeks" used to write the policy NoAutoUpdate = 1 too, which does not expire. The leftover is
        NoAutoUpdate = 1 with a pause date in the past. With AUOptions = 1 it is "Disable updates", and without a pause
        date an administrator may have set it, so both give $false, and so does a value that cannot be read.
        It reads only.

    .PARAMETER IncludeActive
        Also returns $true while the pause still runs. Invoke-PauseUpdate uses it before it writes new dates.

    .EXAMPLE
        if (Test-UpdatePauseLeftover) { "Automatic updates are still off" }
    #>
    param(
        [switch]$IncludeActive
    )

    $policy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
    $noAutoUpdate = Get-RegistryEntryValue -Path $policy -Name "NoAutoUpdate"
    if (-not $noAutoUpdate -or "$($noAutoUpdate.Value)" -ne "1") { return $false }

    $auOptions = Get-RegistryEntryValue -Path $policy -Name "AUOptions"
    if (-not $auOptions -or "$($auOptions.Value)" -eq "1") { return $false }

    $expiry = Get-UpdatePauseExpiry
    if (-not $expiry) { return $false }
    return ([bool]$IncludeActive -or $expiry -le [DateTime]::UtcNow)
}
