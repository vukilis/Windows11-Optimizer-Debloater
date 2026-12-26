function Invoke-UpgradeAvailable {
    <#
    .SYNOPSIS
        Upgrade selected and Upgrade all buttons of the Available upgrades group: upgrades the packages one by one
        in a background task.

    .DESCRIPTION
        Reads the rows of UpgradesList on the UI thread: the ticked ones, or all of them with -All (a row the search
        hides counts too). Each package goes through Invoke-PackageUpgrade, with progress and Cancel between packages.
        OnComplete removes the rows of the packages that were upgraded.

    .PARAMETER All
        Upgrade every package in the list, ticked or not.

    .EXAMPLE
        Invoke-UpgradeAvailable -All
    #>
    param(
        [switch]$All
    )

    $packages = @(foreach ($row in $wpf_UpgradesList.Children) {
        foreach ($part in $row.Child.Children) {
            if ($part -is [System.Windows.Controls.CheckBox] -and ($All -or $part.IsChecked -eq $true)) { $part.Tag }
        }
    })

    if ($packages.Count -eq 0) {
        Write-Host "Upgrade apps: tick the apps to upgrade first" -ForegroundColor Magenta
        Show-TaskStatusNotice -Mode Warning -Text "Upgrade apps: tick the apps to upgrade first"
        return
    }

    Start-BackgroundTask -Name "Upgrade apps" -ArgumentList @{ Packages = $packages } -ScriptBlock {
        param($Packages)
        $upgraded = New-Object System.Collections.Generic.List[string]
        for ($i = 0; $i -lt $Packages.Count; $i++) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Upgrading $($Packages[$i].Name)" -Step ($i + 1) -Total $Packages.Count
            if (Invoke-PackageUpgrade -Package $Packages[$i]) { $upgraded.Add([string]$Packages[$i].Id) }
        }
        Write-Host "Upgraded $($upgraded.Count) of $($Packages.Count) app(s)" -ForegroundColor DarkCyan
        [PSCustomObject]@{ Upgraded = $upgraded.ToArray() }
    } -OnComplete {
        param($Task)
        if (-not $Task.Result) { return }
        $done = @($Task.Result.Upgraded)
        $left = @(foreach ($row in $wpf_UpgradesList.Children) {
            foreach ($part in $row.Child.Children) {
                if ($part -is [System.Windows.Controls.CheckBox] -and $done -notcontains [string]$part.Tag.Id) { $part.Tag }
            }
        })
        Update-UpgradesView -Manager $script:UpgradesManager -Packages $left
    } | Out-Null
}
