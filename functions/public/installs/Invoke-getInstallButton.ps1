function Invoke-getInstallButton {
    <#

    .SYNOPSIS
        This function select all installed apps
        Read installed winget and choco packages

    .DESCRIPTION
        winget and choco are queried in the background runspace. The matching checkboxes are
        checked on the UI thread when the query has finished.
    #>

    Write-Host "Selecting Installed applications" -ForegroundColor Green

    Start-BackgroundTask -Name "Detect installed applications" -ScriptBlock {
        $wingetIds = @()
        $chocoIds = @()

        # Process winget packages
        try {
            Write-TaskProgress "Reading installed winget packages"
            $wingetExportPath = Join-Path $env:TEMP "wingetPackage.json"
            $exportResult = winget export -o $wingetExportPath --accept-source-agreements 2>&1
            if ($LASTEXITCODE -ne 0 -or -not (Test-Path -Path $wingetExportPath)) {
                throw "winget export failed with exit code $LASTEXITCODE. Output: $exportResult"
            }
            $jsonObject = Get-Content -Raw -Path $wingetExportPath -ErrorAction Stop | ConvertFrom-Json
            $wingetIds = @(foreach ($package in $jsonObject.Sources.Packages) { $package.PackageIdentifier })
        } catch {
            Write-Warning "Failed to process winget packages: $_"
        }

        Assert-TaskNotCancelled

        # Process Choco packages
        try {
            $chocoExportPath = Join-Path $env:TEMP "chocoPackage.json"
            if (Get-Command -Name choco -ErrorAction SilentlyContinue) {
                Write-TaskProgress "Reading installed Chocolatey packages"
                choco export -o $chocoExportPath | Out-Null
                if ($LASTEXITCODE -ne 0) {
                    throw "choco export failed with exit code $LASTEXITCODE."
                }
                $chocoObject = Get-Content -Path $chocoExportPath -ErrorAction Stop
                $xml = [xml]$chocoObject
                $chocoIds = @(foreach ($package in $xml.packages.package) { $package.id })
            } else {
                Write-Warning "Chocolatey is not installed. Skipping choco package detection."
            }
        } catch {
            Write-Warning "Failed to process Chocolatey packages: $_"
        }

        [PSCustomObject]@{ Winget = $wingetIds; Choco = $chocoIds }
    } -OnComplete {
        param($Task)

        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }

        $installed = $Task.Result
        foreach ($program in Invoke-APPX) {
            $isInstalled = ($program.Winget -and $installed.Winget -contains $program.Winget) -or
                           ($program.Choco -and $installed.Choco -contains $program.Choco)
            if (-not $isInstalled) { continue }

            $checkBox = $script:DynamicAppCheckBoxes[$program.Id]
            if ($checkBox -and $checkBox.IsEnabled) {
                $checkBox.IsChecked = $true
            }
        }
    }
}
