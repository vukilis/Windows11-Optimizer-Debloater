function Invoke-installButton {
    <#

    .SYNOPSIS
        This function install all selected apps
        Support winget and choco packages

    .DESCRIPTION
        The selection is read on the UI thread; the installs run in the background runspace.
    #>

    $packages = @(Get-SelectedPackages)

    Start-BackgroundTask -Name "Install applications" -ArgumentList @{ Packages = $packages } -ScriptBlock {
        param($Packages)
        Invoke-ManagePackages -Packages $Packages -Manage "Installing"
        Invoke-MessageBox -msg "install"
    }
}
