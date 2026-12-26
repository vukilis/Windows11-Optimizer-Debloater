function Restore-TweakSnapshot {
    <#
    .SYNOPSIS
        Puts back the registry values, service startup types and scheduled task states saved in a snapshot.

    .DESCRIPTION
        Reads a file written by Save-TweakSnapshot and, one change after the other:
        - sets each registry value back to its saved value and type, or deletes it when it was missing;
        - sets each service back to its saved startup type (Automatic, Manual or Disabled);
        - enables or disables each scheduled task as it was.
        Before it changes anything it saves a new snapshot of the same tweaks, so the restore can be undone too.
        Scripts that the tweaks ran are not undone; the result lists those tweaks.
        Reads no controls: call it inside a background task. It reports progress and stops when cancelled.

    .PARAMETER Path
        The snapshot file.

    .OUTPUTS
        An object with Restored (count of changes put back) and Scripts (the tweaks whose scripts were not undone),
        or $null when the file cannot be read.

    .EXAMPLE
        Restore-TweakSnapshot -Path "$env:LOCALAPPDATA\win11deb\history\2026-12-16_104200.json"
    #>
    param(
        [Parameter(Mandatory)][string]$Path
    )

    try {
        $snapshot = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
    } catch {
        Write-Warning "Cannot read the snapshot $Path : $($_.Exception.Message)"
        return $null
    }

    $fields = $snapshot.PSObject.Properties.Name
    $registry = @()
    $services = @()
    $tasks = @()
    $tweaks = @()
    $scripts = @()
    if ($fields -contains 'Registry' -and $snapshot.Registry) { $registry = @($snapshot.Registry) }
    if ($fields -contains 'Services' -and $snapshot.Services) { $services = @($snapshot.Services) }
    if ($fields -contains 'ScheduledTasks' -and $snapshot.ScheduledTasks) { $tasks = @($snapshot.ScheduledTasks) }
    if ($fields -contains 'Tweaks' -and $snapshot.Tweaks) { $tweaks = @($snapshot.Tweaks) }
    if ($fields -contains 'Scripts' -and $snapshot.Scripts) { $scripts = @($snapshot.Scripts) }

    # PowerShell 7 reads the ISO date as a DateTime, 5.1 as a string
    $created = [string]$snapshot.Created
    if ($snapshot.Created -is [datetime]) { $created = $snapshot.Created.ToString("yyyy-MM-dd HH:mm:ss") }
    $created = $created.Replace("T", " ")
    Write-Host "Restoring the snapshot from $created" -ForegroundColor Green

    Assert-TaskNotCancelled
    Write-TaskProgress "Saving the current values"
    Save-TweakSnapshot -TweakNames $tweaks -Action "Restore of $created" | Out-Null

    # Putting back a tweak with "RequiresRestart": true needs a restart too
    Request-Restart -TweakNames $tweaks

    $total = $registry.Count + $services.Count + $tasks.Count
    $step = 0
    $restored = 0

    foreach ($record in $registry) {
        Assert-TaskNotCancelled
        $step++
        Write-TaskProgress "Restoring $($record.Path)\$($record.Name)" -Step $step -Total $total

        # Set through the local Group Policy, because Windows refuses a direct write
        if ($record.PSObject.Properties.Name -contains 'GroupPolicy' -and $record.GroupPolicy) {
            $value = if ($record.Exists) { $record.Value } else { "<RemoveEntry>" }
            Set-GroupPolicyValue -Path $record.Path -Name $record.Name -Value $value | Out-Null
            $restored++
            continue
        }

        if ($record.Exists) {
            $value = $record.Value
            switch ([string]$record.Type) {
                "Binary"      { $value = [byte[]]@($record.Value) }
                "MultiString" { $value = [string[]]@($record.Value) }
            }
            Set-RegistryValue -Path $record.Path -Name $record.Name -Type $record.Type -Value $value | Out-Null
            $restored++
        } else {
            # It was missing: delete it, if a tweak has set it since
            $current = Get-ItemProperty -LiteralPath $record.Path -Name $record.Name -ErrorAction SilentlyContinue
            if ($null -eq $current) {
                Write-Host "$($record.Path)\$($record.Name) is not set, nothing to remove"
                continue
            }
            Set-RegistryValue -Path $record.Path -Name $record.Name -Type $record.Type -Value "<RemoveEntry>" | Out-Null
            $restored++
        }
    }

    foreach ($svc in $services) {
        Assert-TaskNotCancelled
        $step++
        Write-TaskProgress "Restoring service $($svc.Name)" -Step $step -Total $total

        if (@("Automatic", "Manual", "Disabled") -notcontains [string]$svc.StartupType) {
            Write-Warning "Service $($svc.Name) was $($svc.StartupType), which cannot be set back, skipped."
            continue
        }
        Set-WinService -Name $svc.Name -StartupType $svc.StartupType | Out-Null
        $restored++
    }

    foreach ($task in $tasks) {
        Assert-TaskNotCancelled
        $step++
        Write-TaskProgress "Restoring scheduled task $($task.Name)" -Step $step -Total $total

        Set-ScheduledTaskState -Name $task.Name -State $task.State | Out-Null
        $restored++
    }

    if ($scripts.Count -gt 0) {
        Write-Warning "These tweaks also ran scripts, which a snapshot cannot undo: $($scripts -join ', '). Use Undo tweaks for them."
    }
    Write-Host "Restored $restored values from the snapshot of $created" -ForegroundColor Green

    [pscustomobject]@{ Restored = $restored; Scripts = $scripts }
}
