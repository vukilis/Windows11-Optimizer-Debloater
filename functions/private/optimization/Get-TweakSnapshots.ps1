function Get-TweakSnapshots {
    <#
    .SYNOPSIS
        Lists the snapshots that Save-TweakSnapshot wrote, newest first.

    .DESCRIPTION
        Reads each file in %LOCALAPPDATA%\win11deb\history. A file that is not a snapshot is skipped with a warning.
        Returns plain objects: Path, Created (DateTime), Action, Tweaks (count), Changes (count of saved values)
        and Label (one line for the list).

    .EXAMPLE
        Get-TweakSnapshots | Select-Object -First 1
    #>

    $folder = Join-Path $env:LOCALAPPDATA "win11deb\history"
    if (-not (Test-Path -LiteralPath $folder)) { return }

    foreach ($file in @(Get-ChildItem -LiteralPath $folder -Filter *.json -File | Sort-Object LastWriteTime -Descending)) {
        try {
            $snapshot = Get-Content -LiteralPath $file.FullName -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
        } catch {
            Write-Warning "Snapshot $($file.Name) cannot be read, skipped: $($_.Exception.Message)"
            continue
        }
        $fields = $snapshot.PSObject.Properties.Name
        if ($fields -notcontains 'Registry' -or $fields -notcontains 'Created') {
            Write-Warning "Snapshot $($file.Name) is not a tweak snapshot, skipped."
            continue
        }

        $created = $file.LastWriteTime
        $parsed = [datetime]::MinValue
        if ($snapshot.Created -is [datetime]) {
            $created = $snapshot.Created   # PowerShell 7 reads the ISO date as a DateTime, 5.1 as a string
        } elseif ([datetime]::TryParseExact([string]$snapshot.Created, "yyyy-MM-ddTHH:mm:ss", [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::None, [ref]$parsed)) {
            $created = $parsed
        }

        $action = "Changes"
        if ($fields -contains 'Action' -and $snapshot.Action) { $action = [string]$snapshot.Action }
        $tweakCount = 0
        if ($fields -contains 'Tweaks') { $tweakCount = @($snapshot.Tweaks).Count }
        $changes = @($snapshot.Registry).Count
        if ($fields -contains 'Services') { $changes += @($snapshot.Services).Count }
        if ($fields -contains 'ScheduledTasks') { $changes += @($snapshot.ScheduledTasks).Count }

        $tweakText = "$tweakCount tweaks"
        if ($tweakCount -eq 1) { $tweakText = "1 tweak" }

        [pscustomobject]@{
            Path    = $file.FullName
            Created = $created
            Action  = $action
            Tweaks  = $tweakCount
            Changes = $changes
            Label   = "$($created.ToString('yyyy-MM-dd HH:mm:ss'))  -  before $action ($tweakText)"
        }
    }
}
