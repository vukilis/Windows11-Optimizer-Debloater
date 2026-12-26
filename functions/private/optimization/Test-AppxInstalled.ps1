function Test-AppxInstalled {
    <#
    .SYNOPSIS
        Returns whether the current user has an AppX app, from the registry.

    .DESCRIPTION
        Windows keeps a key per installed package of the user. Reading it takes a few milliseconds, so it can run on the
        UI thread, and it works in PowerShell 7 without the Appx module. For a Store app; a few parts of Windows itself
        have such a key without being listed by Get-AppxPackage. When the keys cannot be found, it returns $true.

    .PARAMETER Name
        The package name, without version and publisher.

    .EXAMPLE
        Test-AppxInstalled -Name "MicrosoftWindows.Client.WebExperience"
    #>
    param(
        [Parameter(Mandatory)][string]$Name
    )

    $packages = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\Repository\Packages"
    if (-not (Test-Path -LiteralPath $packages)) { return $true }
    return [bool](Test-Path -Path "$packages\$($Name)_*")
}
