function Invoke-ManageInstall {
    <#
    .SYNOPSIS
        Installs, uninstalls or upgrades one app with winget or Chocolatey, and returns what came of it.

    .DESCRIPTION
        Runs the package manager, waits for it and reads its exit code (Get-PackageExitResult). Returns an object with
        Name, Outcome (Done, Unchanged or Failed) and Reason. A failure also writes a warning, and a change that needs
        a restart of Windows is recorded with Request-Restart. Safe to call in a background task.

    .PARAMETER program
        The name of the app, for the messages.

    .PARAMETER PackageManger
        winget or choco.

    .PARAMETER PackageName
        The id of the package in that package manager.

    .PARAMETER manage
        Installing, Uninstalling or Upgrading.

    .EXAMPLE
        Invoke-ManageInstall -PackageManger "winget" -manage "Installing" -program "Git" -PackageName "Git.Git"
    #>
    param(
        [string]$program,
        [string]$PackageManger,
        [string]$PackageName,
        [ValidateSet("Installing", "Uninstalling", "Upgrading")]
        [string]$manage
    )

    $result = [PSCustomObject]@{ Name = $program; Outcome = "Failed"; Reason = "" }
    $colors = @{ Installing = "Green"; Uninstalling = "Red"; Upgrading = "Blue" }

    if ($PackageManger -eq "choco") {
        $exe = "choco"
        $chocoExe = Get-Item "$env:ChocolateyInstall\choco.exe" -ErrorAction Ignore
        $available = [bool]((Get-Command -Name choco -ErrorAction Ignore) -and $chocoExe -and $chocoExe.VersionInfo.ProductVersion)
        $verbs = @{ Installing = "install"; Uninstalling = "uninstall"; Upgrading = "upgrade" }
        $arguments = "$($verbs[$manage]) $PackageName -y"
    } else {
        $exe = "winget"
        $available = [bool](Get-Command -Name winget -ErrorAction Ignore)
        $arguments = switch ($manage) {
            "Installing"   { "install --id $PackageName -e --accept-source-agreements --accept-package-agreements --disable-interactivity --silent" }
            "Uninstalling" { "uninstall --id $PackageName -e --purge --force --disable-interactivity --silent" }
            "Upgrading"    { "upgrade --id $PackageName -e --accept-source-agreements --accept-package-agreements --disable-interactivity --silent --force" }
        }
    }

    if (-not $available) {
        $result.Reason = if ($exe -eq "choco") { "Chocolatey is not installed" } else { "winget is not installed" }
        Write-Warning "$program was skipped: $($result.Reason)"
        return $result
    }

    Write-Host "$manage $program package" -ForegroundColor $colors[$manage]
    $process = $null
    try {
        $process = Start-Process -FilePath $exe -ArgumentList $arguments -NoNewWindow -Wait -PassThru -ErrorAction Stop
    } catch {
        $result.Reason = "$exe could not start: $($_.Exception.Message)"
        Write-Warning "$($program): $($result.Reason)"
        return $result
    }

    $exit = Get-PackageExitResult -PackageManager $exe -Manage $manage -ExitCode $process.ExitCode
    $result.Outcome = $exit.Outcome
    $result.Reason = $exit.Reason
    if ($exit.RestartNeeded) { Request-Restart -Reason $program }
    if ($exit.Outcome -eq "Failed") { Write-Warning "$manage $program failed: $($exit.Reason)" }
    return $result
}
