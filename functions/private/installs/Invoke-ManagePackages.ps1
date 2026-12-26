function Invoke-ManagePackages {
    <#
    .SYNOPSIS
        Installs, uninstalls or upgrades a list of packages, one after the other, and returns one result per package.

    .DESCRIPTION
        Meant to run in a background task: it reports progress per package and stops between two
        packages when the user cancels. Each result has Name, Outcome (Done, Unchanged or Failed), Reason and
        Item (the package itself, so that Retry failed can run it again). Write-ResultSummary sums them up.

    .PARAMETER Packages
        Objects with Name, PackageManager and PackageName, as returned by Get-SelectedPackages.

    .PARAMETER Manage
        Installing, Uninstalling or Upgrading.

    .EXAMPLE
        $results = @(Invoke-ManagePackages -Packages $packages -Manage "Installing")
    #>
    param (
        $Packages,

        [ValidateSet("Installing", "Uninstalling", "Upgrading")]
        [string]$Manage
    )

    $packageList = @($Packages)
    for ($i = 0; $i -lt $packageList.Count; $i++) {
        Assert-TaskNotCancelled
        $package = $packageList[$i]
        Write-TaskProgress "$Manage $($package.Name)" -Step ($i + 1) -Total $packageList.Count
        $result = Invoke-ManageInstall -PackageManger $package.PackageManager -manage $Manage -program $package.Name -PackageName $package.PackageName
        [PSCustomObject]@{ Name = $package.Name; Outcome = $result.Outcome; Reason = $result.Reason; Item = $package }
    }
}
