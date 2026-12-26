function Get-UpdatePauseButton {
    <#
    .SYNOPSIS
        Returns the label of the UPDATES tab button that turns automatic updates on again after an ended pause.

    .DESCRIPTION
        Both buttons remove NoAutoUpdate (see Test-UpdatePauseLeftover). A PC with the recommended settings
        (Invoke-UpdatesSecurity) gets "Apply recommended", because "Restore defaults" would remove them. It reads only.

    .EXAMPLE
        Get-UpdatePauseButton
    #>

    $policy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate"
    $feature = Get-RegistryEntryValue -Path $policy -Name "DeferFeatureUpdatesPeriodInDays"
    $quality = Get-RegistryEntryValue -Path $policy -Name "DeferQualityUpdatesPeriodInDays"
    if ($feature -and $quality -and "$($feature.Value)" -eq "365" -and "$($quality.Value)" -eq "4") { return "Apply recommended" }
    return "Restore defaults"
}
