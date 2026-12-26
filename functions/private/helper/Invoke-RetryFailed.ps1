function Invoke-RetryFailed {
    <#
    .SYNOPSIS
        Retry failed button of the panel above the status bar: runs only the failed items of the last install,
        uninstall or debloat task again. UI thread only.

    .EXAMPLE
        Invoke-RetryFailed
    #>

    $failed = $script:FailedTaskItems
    if (-not $failed) { return }

    if ($failed.Action -eq "Removing") {
        Start-AppxRemovalTask -Names @($failed.Items) -SkipTeams
    } else {
        Start-PackageTask -Packages @($failed.Items) -Manage $failed.Action
    }
}
