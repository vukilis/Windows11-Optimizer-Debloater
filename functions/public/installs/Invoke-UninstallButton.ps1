function Invoke-UninstallButton {
    <#

    .SYNOPSIS
        This function uninstall all selected apps

    .DESCRIPTION
        The selection is read on the UI thread; the uninstalls run in the background runspace (Start-PackageTask).
    #>

    Start-PackageTask -Packages @(Get-SelectedPackages) -Manage "Uninstalling"
}
