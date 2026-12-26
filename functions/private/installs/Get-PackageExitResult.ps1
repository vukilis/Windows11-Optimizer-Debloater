function Get-PackageExitResult {
    <#
    .SYNOPSIS
        Says what an exit code of winget or Chocolatey means for an install, uninstall or upgrade.

    .DESCRIPTION
        Returns an object with:
        - Outcome: Done, Unchanged (nothing to do: already up to date, or not installed when uninstalling) or Failed;
        - Reason: why, in a few words, for Unchanged and Failed ("" for Done);
        - RestartNeeded: $true when Windows must restart to finish, or before the package can be installed.

        The winget codes are listed by "winget error <code>" and in the returnCodes.md of winget-cli.
        Reads and changes nothing.

    .PARAMETER PackageManager
        winget or choco.

    .PARAMETER Manage
        Installing, Uninstalling or Upgrading.

    .PARAMETER ExitCode
        The exit code of the process.

    .EXAMPLE
        Get-PackageExitResult -PackageManager winget -Manage Installing -ExitCode -1978335189
    #>
    param(
        [Parameter(Mandatory)][string]$PackageManager,

        [Parameter(Mandatory)]
        [ValidateSet("Installing", "Uninstalling", "Upgrading")]
        [string]$Manage,

        [Parameter(Mandatory)][int]$ExitCode
    )

    $outcome = "Failed"
    $reason = ""
    $restart = $false

    if ($PackageManager -eq "choco") {
        switch ($ExitCode) {
            0       { $outcome = "Done" }
            1641    { $outcome = "Done"; $restart = $true }
            3010    { $outcome = "Done"; $restart = $true }
            1602    { $reason = "cancelled in the installer" }
            1603    { $reason = "the installer reported an error" }
            1618    { $reason = "another installation is running" }
            default { $reason = "see the console" }
        }
        if ($Manage -eq "Uninstalling" -and ($ExitCode -eq 1605 -or $ExitCode -eq 1614)) {
            $outcome = "Unchanged"
            $reason = "not installed"
        }
        if ($outcome -eq "Failed") { $reason = "$reason (Chocolatey exit code $ExitCode)" }
    } else {
        $code = "{0:X8}" -f $ExitCode
        switch ($code) {
            "00000000" { $outcome = "Done" }
            "8A150109" { $outcome = "Done"; $restart = $true }
            "8A15010B" { $outcome = "Done"; $restart = $true }
            "8A15010A" { $reason = "restart Windows, then try again"; $restart = $true }
            "8A15002B" { $outcome = "Unchanged"; $reason = "already up to date" }
            "8A150061" { $outcome = "Unchanged"; $reason = "already installed" }
            "8A15010D" { $outcome = "Unchanged"; $reason = "another version is already installed" }
            "8A15010E" { $outcome = "Unchanged"; $reason = "a newer version is already installed" }
            "8A150014" { $reason = "winget did not find the package" }
            "8A150006" { $reason = "the installer could not run or reported an error" }
            "8A150008" { $reason = "the download failed" }
            "8A150010" { $reason = "no installer for this PC" }
            "8A150011" { $reason = "the downloaded file does not match its checksum" }
            "8A150030" { $reason = "the uninstaller reported an error" }
            "8A150056" { $reason = "it cannot be installed as administrator" }
            "8A150101" { $reason = "the app is running, close it first" }
            "8A150102" { $reason = "another installation is running" }
            "8A150103" { $reason = "a file is in use, close the app first" }
            "8A150104" { $reason = "something it needs is not installed" }
            "8A150105" { $reason = "the disk is full" }
            "8A150107" { $reason = "no internet connection" }
            "8A15010C" { $reason = "cancelled in the installer" }
            "8A15010F" { $reason = "blocked by a policy of your organization" }
            default    { $reason = "see the console" }
        }
        # When uninstalling, "not found" means that the app is not installed
        if ($Manage -eq "Uninstalling" -and $code -eq "8A150014") {
            $outcome = "Unchanged"
            $reason = "not installed"
        }
        if ($outcome -eq "Failed") { $reason = "$reason (winget exit code 0x$code)" }
    }

    return [PSCustomObject]@{ Outcome = $outcome; Reason = $reason; RestartNeeded = $restart }
}
