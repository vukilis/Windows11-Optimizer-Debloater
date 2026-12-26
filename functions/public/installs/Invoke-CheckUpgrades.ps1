function Invoke-CheckUpgrades {
    <#
    .SYNOPSIS
        Check for upgrades button of the INSTALL tab: lists every installed package that has a newer version.

    .DESCRIPTION
        Uses the package manager picked on the tab (Winget or Chocolatey). Get-AvailableUpgrades runs in a background
        task, then OnComplete shows the Available upgrades group at the top of the app list (Update-UpgradesView).
        This lists apps installed in any way, not only the apps of the catalog.

    .EXAMPLE
        Invoke-CheckUpgrades
    #>

    $manager = "winget"
    if ($wpf_PkgMgrChoco.IsChecked -eq $true) { $manager = "choco" }

    Start-BackgroundTask -Name "Check for upgrades" -ArgumentList @{ Manager = $manager } -ScriptBlock {
        param($Manager)
        Write-TaskProgress "Asking $Manager for newer versions"
        [PSCustomObject]@{ Manager = $Manager; Packages = @(Get-AvailableUpgrades -Manager $Manager) }
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Update-UpgradesView -Manager $Task.Result.Manager -Packages @($Task.Result.Packages)
    } | Out-Null
}
