function Invoke-TweakHistoryFolder {
    <#
    .SYNOPSIS
        Opens the folder that holds the tweak snapshots (%LOCALAPPDATA%\win11deb\history) in Explorer.

    .EXAMPLE
        Invoke-TweakHistoryFolder
    #>

    $folder = Join-Path $env:LOCALAPPDATA "win11deb\history"
    try {
        if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop | Out-Null }
        Start-Process -FilePath "explorer.exe" -ArgumentList "`"$folder`"" -ErrorAction Stop
    } catch {
        Write-Warning "Cannot open $folder : $($_.Exception.Message)"
        Show-TaskStatusNotice -Text "Cannot open the snapshot folder." -Mode Failed
    }
}
