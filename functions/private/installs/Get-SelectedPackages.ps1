function Get-SelectedPackages {
    <#
    .SYNOPSIS
        Reads the checked apps on the INSTALL tab and returns which package to run for each.

    .DESCRIPTION
        Runs on the UI thread, because it reads the app checkboxes. Returns plain objects
        (Name, PackageManager, PackageName) that can be handed to a background task.
        Chocolatey is used when it is the selected package manager and the app has a choco
        package; otherwise winget is used.
    #>

    $packageManager = $script:SelectedPackageManager

    foreach ($program in Invoke-APPX) {
        $checkBox = $script:DynamicAppCheckBoxes[$program.Id]
        if (-not $checkBox -or $checkBox.IsChecked -ne $true -or $checkBox.IsEnabled -ne $true) {
            continue
        }

        if ($packageManager -eq "choco" -and $program.Choco -ne $null -and $program.Choco -ne '') {
            [PSCustomObject]@{ Name = $program.Name; PackageManager = "choco"; PackageName = $program.Choco }
        }
        elseif ($program.Winget) {
            [PSCustomObject]@{ Name = $program.Name; PackageManager = "winget"; PackageName = $program.Winget }
        }
    }
}
