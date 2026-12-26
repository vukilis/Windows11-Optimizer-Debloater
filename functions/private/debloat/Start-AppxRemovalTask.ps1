function Start-AppxRemovalTask {
    <#
    .SYNOPSIS
        Removes AppX apps in a background task, then shows how many were removed and which failed.

    .DESCRIPTION
        Used by the Uninstall button of the DEBLOAT tab and by Retry failed. UI thread only.

    .PARAMETER Names
        AppX package names, as in msAppxDebloat.json.

    .PARAMETER SkipTeams
        Do not remove Microsoft Teams as well. Retry failed uses it: the first run has done that already.

    .EXAMPLE
        Start-AppxRemovalTask -Names "Microsoft.BingNews"
    #>
    param(
        [Parameter(Mandatory)][string[]]$Names,
        [switch]$SkipTeams
    )

    # The failed items of an earlier run; they stay when this run cannot start
    if (-not $script:BackgroundTask) { Update-TaskFailures }

    Start-BackgroundTask -Name "Remove APPX packages" -ArgumentList @{ AppxNames = $Names; RemoveTeams = (-not $SkipTeams) } -ScriptBlock {
        param($AppxNames, $RemoveTeams)

        $results = @(Invoke-RemoveAppxPackages -Names $AppxNames)

        if ($RemoveTeams) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Removing Microsoft Teams"
            Invoke-UninstallTeams | Out-Null
        }

        Write-ResultSummary -Results $results -Action "Removing"
        [PSCustomObject]@{ Results = $results }
    } -OnComplete {
        param($Task)
        # A switch of a removed app goes off (Widgets), also when the task was cancelled halfway
        Update-TweakSwitches
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }

        # The list of failed apps shows the names the tab shows, not the package names
        foreach ($result in $Task.Result.Results) {
            if ($script:AppxDisplayNames.ContainsKey($result.Item)) { $result.Name = $script:AppxDisplayNames[$result.Item] }
        }
        Show-TaskResults -TaskName $Task.Name -Action "Removing" -Results $Task.Result.Results -Notices $Task.Notices
    } | Out-Null
}
