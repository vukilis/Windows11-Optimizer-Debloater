function Invoke-installButton {
    <#

    .SYNOPSIS
        This function install all selected apps
        Support winget and choco packages

    .DESCRIPTION
        The selection is read on the UI thread; the installs run in the background runspace (Start-PackageTask).
    #>

    Start-PackageTask -Packages @(Get-SelectedPackages) -Manage "Installing"
}
