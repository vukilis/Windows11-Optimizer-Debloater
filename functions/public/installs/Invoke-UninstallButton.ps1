function Invoke-UninstallButton {
    <#

    .SYNOPSIS
        This function uninstall all selected apps

    .DESCRIPTION
        The selection is read on the UI thread; the uninstalls run in the background runspace.
    #>

    $packages = @(Get-SelectedPackages)

    Start-BackgroundTask -Name "Uninstall applications" -ArgumentList @{ Packages = $packages } -ScriptBlock {
        param($Packages)
        Invoke-ManagePackages -Packages $Packages -Manage "Uninstalling"
        Invoke-MessageBox -msg "uninstall"
    }
}
