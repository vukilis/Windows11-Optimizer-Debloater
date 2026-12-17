function Invoke-ApplyConfigFile {
    <#
    .SYNOPSIS
        Applies a configuration JSON file without launching the GUI (headless -Config).
    .PARAMETER ConfigPath
        Path to the configuration JSON file, as the Export button of the CONFIG tab writes it.
    .EXAMPLE
        Invoke-ApplyConfigFile -ConfigPath .\config.json
    #>
    param(
        [Parameter(Mandatory=$true)]
        [string]$ConfigPath
    )

    if (-not (Test-Path $ConfigPath)) {
        Write-Error "Config file not found: $ConfigPath"
        return $false
    }

    try {
        $configObject = Get-Content -Path $ConfigPath -Raw -ErrorAction Stop | ConvertFrom-Json
    } catch {
        Write-Error "Failed to parse config file: $_"
        return $false
    }

    return (Invoke-ApplyConfig -Config $configObject -Source "Config file $([System.IO.Path]::GetFileName($ConfigPath))")
}
