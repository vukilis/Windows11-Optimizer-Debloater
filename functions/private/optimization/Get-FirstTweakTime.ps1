function Get-FirstTweakTime {
    <#
    .SYNOPSIS
        Returns when this app first changed a tweak on this PC, or $null when it never has.

    .DESCRIPTION
        Save-TweakSnapshot writes the time of the first snapshot once to %LOCALAPPDATA%\win11deb\first-tweak.txt.
        Without that file (snapshots made before it existed), the oldest snapshot that is left counts.
        Safe to call in a background task.

    .EXAMPLE
        Get-FirstTweakTime
    #>

    $marker = Join-Path $env:LOCALAPPDATA "win11deb\first-tweak.txt"
    if (Test-Path -LiteralPath $marker) {
        $text = ""
        try { $text = ([string](Get-Content -LiteralPath $marker -Raw -ErrorAction Stop)).Trim() } catch {
            Write-Warning "Could not read $marker : $($_.Exception.Message)"
        }
        $parsed = [datetime]::MinValue
        if ([datetime]::TryParseExact($text, "yyyy-MM-ddTHH:mm:ss", [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) {
            return $parsed
        }
    }

    $oldest = @(Get-TweakSnapshots | Sort-Object Created | Select-Object -First 1)
    if ($oldest.Count -gt 0) { return [datetime]$oldest[0].Created }
    return $null
}
