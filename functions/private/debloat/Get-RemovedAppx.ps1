function Get-RemovedAppx {
    <#
    .SYNOPSIS
        Lists the apps of msAppxDebloat.json that are not installed for the current user, and how each can come back.

    .DESCRIPTION
        Reads the installed packages in Windows PowerShell (Invoke-WindowsPowerShell): the current user's
        (Get-AppxPackage), every user's (Get-AppxPackage -AllUsers) and the provisioned ones
        (Get-AppxProvisionedPackage -Online). An app matches a package the way Remove-WinDebloatAPPX does: *<name>*.

        For each app that the current user does not have, Source says how Restore-WinDebloatAPPX brings it back:
        - Local: the package files are still on the PC (another user has it, or it is provisioned), so its
          AppxManifest.xml (Manifest) is registered again;
        - Store: it is gone, and the entry has a storeId, so it is installed from the Microsoft Store with winget;
        - None: neither, so it cannot be restored here.
        Returns plain objects (Id, Name, Content, StoreId, Manifest, Source), so it runs in a background task.

    .PARAMETER Apps
        The entries of msAppxDebloat.json (id, name, content, optional storeId). Defaults to $appx.

    .EXAMPLE
        Get-RemovedAppx | Where-Object Source -ne None
    #>
    param(
        [object[]]$Apps
    )

    if (-not $PSBoundParameters.ContainsKey('Apps')) {
        $Apps = @($appx | ForEach-Object { $_ | ConvertFrom-Json })
    }

    $script = @'
$sortKey = { try { [version]$_.Version } catch { [version]'0.0' } }
$user = @(Get-AppxPackage | ForEach-Object { $_.Name })
$all = @(Get-AppxPackage -AllUsers | Where-Object { $_.InstallLocation } | Sort-Object $sortKey -Descending |
    ForEach-Object { [pscustomobject]@{ Name = $_.Name; Location = $_.InstallLocation } })
$provisioned = @(Get-AppxProvisionedPackage -Online | Sort-Object $sortKey -Descending |
    ForEach-Object { [pscustomobject]@{ Name = $_.DisplayName; Location = $_.InstallLocation } })
[pscustomobject]@{ User = $user; All = $all; Provisioned = $provisioned } | ConvertTo-Json -Depth 3 -Compress
'@

    $packages = $null
    try {
        $packages = Invoke-WindowsPowerShell -Script $script | ConvertFrom-Json -ErrorAction Stop
    } catch {
        Write-Warning "Could not read the installed apps: $($_.Exception.Message)"
        return
    }
    if (-not $packages) {
        Write-Warning "Could not read the installed apps: Windows PowerShell returned nothing"
        return
    }

    $userNames = @($packages.User)
    $locations = @(@($packages.All) + @($packages.Provisioned) | Where-Object { $_ -and $_.Location })

    $result = New-Object System.Collections.Generic.List[object]
    foreach ($app in $Apps) {
        $pattern = "*$($app.name)*"
        if (@($userNames | Where-Object { $_ -like $pattern }).Count -gt 0) { continue }

        # Get-AppxPackage gives the package folder, Get-AppxProvisionedPackage the manifest itself, as %SYSTEMDRIVE%\...
        $manifest = $null
        foreach ($package in @($locations | Where-Object { $_.Name -like $pattern })) {
            $path = [Environment]::ExpandEnvironmentVariables([string]$package.Location)
            if ($path -notlike "*.xml") { $path = Join-Path $path "AppxManifest.xml" }
            if (Test-Path -LiteralPath $path) { $manifest = $path; break }
        }

        $storeId = $null
        if ($app.PSObject.Properties.Name -contains 'storeId' -and $app.storeId) { $storeId = [string]$app.storeId }

        $content = [string]$app.name
        if ($app.PSObject.Properties.Name -contains 'content' -and $app.content) { $content = [string]$app.content }

        $source = "None"
        if ($manifest) { $source = "Local" } elseif ($storeId) { $source = "Store" }

        $result.Add([PSCustomObject]@{
            Id       = [string]$app.id
            Name     = [string]$app.name
            Content  = $content
            StoreId  = $storeId
            Manifest = $manifest
            Source   = $source
        })
    }

    return $result.ToArray()
}
