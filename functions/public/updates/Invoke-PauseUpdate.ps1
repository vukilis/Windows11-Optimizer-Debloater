function Invoke-PauseUpdate {
    <#

    .SYNOPSIS
        Pause Windows Update for up to 35 days or 5 weeks.

    .DESCRIPTION
        Writes only the pause dates, as the Windows Settings app does, so Windows ends the pause itself. Earlier
        versions also set the policy NoAutoUpdate, which does not expire. It is removed here when such a pause left it
        (Test-UpdatePauseLeftover), but not in "Disable updates" mode or when there is no pause date next to it.

    #>

    Write-Host "Pausing Windows Update for 5 weeks..." -ForegroundColor Green

    $windowsUpdateUXPath = "HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings"

    # Before the new dates, because the old one tells whether an earlier pause set the policy
    If (Test-UpdatePauseLeftover -IncludeActive) {
        try {
            Remove-ItemProperty `
                -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" `
                -Name "NoAutoUpdate" `
                -ErrorAction Stop
            Write-Host "Removed the NoAutoUpdate policy of an earlier pause, so that automatic updates start again after this one."
        } catch {
            Write-Warning "Could not remove the NoAutoUpdate policy of an earlier pause: $($_.Exception.Message)"
        }
    }

    # Make sure the required registry path exists
    If (!(Test-Path $windowsUpdateUXPath)) {
        New-Item -Path $windowsUpdateUXPath -Force | Out-Null
    }

    # Calculate pause start and expiry dates. With the invariant culture, or some regional formats write another
    # calendar year or time separator, which Windows cannot read as a date.
    $culture = [System.Globalization.CultureInfo]::InvariantCulture
    $pauseStart = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ", $culture)
    $pauseEnd = (Get-Date).AddDays(35).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ssZ", $culture)

    # Set Windows Update pause dates
    Set-ItemProperty `
        -Path $windowsUpdateUXPath `
        -Name "PauseUpdatesStartTime" `
        -Value $pauseStart

    Set-ItemProperty `
        -Path $windowsUpdateUXPath `
        -Name "PauseUpdatesExpiryTime" `
        -Value $pauseEnd

    Set-ItemProperty `
        -Path $windowsUpdateUXPath `
        -Name "PauseFeatureUpdatesStartTime" `
        -Value $pauseStart

    Set-ItemProperty `
        -Path $windowsUpdateUXPath `
        -Name "PauseFeatureUpdatesEndTime" `
        -Value $pauseEnd

    Set-ItemProperty `
        -Path $windowsUpdateUXPath `
        -Name "PauseQualityUpdatesStartTime" `
        -Value $pauseStart

    Set-ItemProperty `
        -Path $windowsUpdateUXPath `
        -Name "PauseQualityUpdatesEndTime" `
        -Value $pauseEnd

    # Date displayed to the user
    $pauseDateOnly = (Get-Date).AddDays(35).ToString("yyyy-MM-dd")

    Art -artN "
======================================
-- Updates paused until $pauseDateOnly --
======================================
" -ch DarkGreen
}