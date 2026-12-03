function Invoke-UpgradeButton {
    <#

    .SYNOPSIS
        This function upgrade all selected apps

    .DESCRIPTION
        The selection is read on the UI thread; the upgrades run in the background runspace.
    #>

    $packages = @(Get-SelectedPackages)

    Start-BackgroundTask -Name "Upgrade applications" -ArgumentList @{ Packages = $packages } -ScriptBlock {
        param($Packages)
        Invoke-ManagePackages -Packages $Packages -Manage "Upgrading"
        Invoke-MessageBox -msg "upgrade"
    }
}
