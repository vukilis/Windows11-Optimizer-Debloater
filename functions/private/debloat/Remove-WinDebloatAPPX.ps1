function Remove-WinDebloatAPPX {
    <#
    .SYNOPSIS
        Removes an AppX app for the current user and for new accounts, and checks that it is gone.

    .DESCRIPTION
        In Windows PowerShell (Invoke-WindowsPowerShell): removes every package whose name matches *<Name>* for the
        current user (Remove-AppxPackage), then the provisioned one that Windows installs for new accounts
        (Remove-AppxProvisionedPackage), and reads both lists again.

        Returns an object with Name, Outcome and Reason:
        - Done: the app was there and is gone;
        - Unchanged: it was not there to begin with;
        - Failed: a package is still there, or the packages could not be read. This also writes a warning.
        Safe to call in a background task.

    .PARAMETER Name
        The AppX package name, as in msAppxDebloat.json.

    .EXAMPLE
        Remove-WinDebloatAPPX -Name "Microsoft.Microsoft3DViewer"
    #>
    param (
        [Parameter(Mandatory)][string]$Name
    )

    Write-Host "Removing $Name"
    $result = [PSCustomObject]@{ Name = $Name; Outcome = "Failed"; Reason = "" }

    # The first line is the only one with the name in it, so the rest needs no escaping
    $script = "`$pattern = '*$($Name.Replace("'", "''"))*'`n" + @'
$errors = New-Object System.Collections.Generic.List[string]
$read = @{ Failed = $false }
function Read-User {
    try { Get-AppxPackage -ErrorAction Stop | Where-Object { $_.Name -like $pattern } } catch { $read.Failed = $true; $errors.Add($_.Exception.Message) }
}
function Read-Provisioned {
    try { Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -like $pattern } } catch { $read.Failed = $true; $errors.Add($_.Exception.Message) }
}
$user = @(Read-User)
$provisioned = @(Read-Provisioned)
foreach ($package in $user) {
    try { Remove-AppxPackage -Package $package.PackageFullName -ErrorAction Stop } catch { $errors.Add($_.Exception.Message) }
}
foreach ($package in $provisioned) {
    try { Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null } catch { $errors.Add($_.Exception.Message) }
}
$userLeft = 0
$provisionedLeft = 0
if ($user.Count -gt 0) { $userLeft = @(Read-User).Count }
if ($provisioned.Count -gt 0) { $provisionedLeft = @(Read-Provisioned).Count }
[pscustomobject]@{
    Found           = $user.Count + $provisioned.Count
    UserLeft        = $userLeft
    ProvisionedLeft = $provisionedLeft
    ReadFailed      = $read.Failed
    Error           = (@($errors) | Select-Object -First 1)
} | ConvertTo-Json -Compress
'@

    $state = $null
    try {
        $state = Invoke-WindowsPowerShell -Script $script | ConvertFrom-Json -ErrorAction Stop
    } catch {
        $result.Reason = "the answer of Windows PowerShell could not be read: $($_.Exception.Message)"
    }

    if ($state) {
        $detail = ""
        # Appx errors run over several lines; the first one says what went wrong
        if ($state.Error) { $detail = ([string]$state.Error -split "\r?\n")[0].Trim() }

        if ($state.UserLeft -gt 0) {
            $result.Reason = "still installed for your account"
        } elseif ($state.ProvisionedLeft -gt 0) {
            $result.Reason = "removed for your account, but Windows still installs it for new accounts"
        } elseif ($state.ReadFailed) {
            $result.Reason = "the installed apps could not be read"
        } elseif ($state.Found -gt 0) {
            $result.Outcome = "Done"
        } else {
            $result.Outcome = "Unchanged"
            $result.Reason = "not installed"
        }
        if ($result.Outcome -eq "Failed" -and $detail) { $result.Reason += ": $detail" }
    } elseif (-not $result.Reason) {
        $result.Reason = "Windows PowerShell returned nothing"
    }

    if ($result.Outcome -eq "Failed") { Write-Warning "Could not remove $($Name): $($result.Reason)" }
    return $result
}
