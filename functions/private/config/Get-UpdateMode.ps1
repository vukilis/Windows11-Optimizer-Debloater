function Get-UpdateMode {
    <#
    .SYNOPSIS
        Returns which choice of the UPDATES tab is active: disable, pause, pauseExpired, security or default.

    .DESCRIPTION
        Reads the values that Invoke-UpdatesDisable, Invoke-PauseUpdate and Invoke-UpdatesSecurity write. Anything else is
        "default". It reads only.

        "pauseExpired" is not a choice but a state to repair: the pause of an earlier version has ended, but its policy
        still keeps automatic updates off (Test-UpdatePauseLeftover). It comes before "security", because the
        recommended settings do not work in that state either. The export names the button to press instead of writing it.

    .EXAMPLE
        Get-UpdateMode
    #>

    $policy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
    $read = {
        param($Path, $Name)
        $entry = Get-RegistryEntryValue -Path $Path -Name $Name
        if ($entry) { "$($entry.Value)" } else { "" }
    }

    if ((& $read "$policy\AU" "NoAutoUpdate") -eq "1" -and (& $read "$policy\AU" "AUOptions") -eq "1") { return "disable" }

    $expiry = Get-UpdatePauseExpiry
    if ($expiry -and $expiry -gt [DateTime]::UtcNow) { return "pause" }
    if (Test-UpdatePauseLeftover) { return "pauseExpired" }

    if ((& $read $policy "DeferFeatureUpdatesPeriodInDays") -eq "365" -and (& $read $policy "DeferQualityUpdatesPeriodInDays") -eq "4") { return "security" }
    return "default"
}
