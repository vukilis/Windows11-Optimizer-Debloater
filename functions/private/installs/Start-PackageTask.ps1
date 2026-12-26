function Start-PackageTask {
    <#
    .SYNOPSIS
        Installs or uninstalls packages in a background task, then shows how many succeeded and which failed.

    .DESCRIPTION
        Used by the Install / Upgrade and Uninstall buttons and by Retry failed. UI thread only.

    .PARAMETER Packages
        Objects with Name, PackageManager and PackageName, as returned by Get-SelectedPackages.

    .PARAMETER Manage
        Installing or Uninstalling.

    .EXAMPLE
        Start-PackageTask -Packages (Get-SelectedPackages) -Manage "Installing"
    #>
    param(
        [object[]]$Packages = @(),

        [ValidateSet("Installing", "Uninstalling")]
        [string]$Manage
    )

    $name = if ($Manage -eq "Installing") { "Install applications" } else { "Uninstall applications" }

    $packageList = @($Packages | Where-Object { $_ })
    if ($packageList.Count -eq 0) {
        Write-Host "$($name): tick the apps first" -ForegroundColor Magenta
        Show-TaskStatusNotice -Mode Warning -Text "$($name): tick the apps first"
        return
    }

    # The failed items of an earlier run; they stay when this run cannot start
    if (-not $script:BackgroundTask) { Update-TaskFailures }

    Start-BackgroundTask -Name $name -ArgumentList @{ Packages = $packageList; Manage = $Manage } -State $Manage -ScriptBlock {
        param($Packages, $Manage)
        $results = @(Invoke-ManagePackages -Packages $Packages -Manage $Manage)
        Write-ResultSummary -Results $results -Action $Manage
        [PSCustomObject]@{ Results = $results }
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Show-TaskResults -TaskName $Task.Name -Action $Task.State -Results $Task.Result.Results -Notices $Task.Notices
    } | Out-Null
}
