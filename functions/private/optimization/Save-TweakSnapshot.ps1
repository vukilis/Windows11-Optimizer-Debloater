function Save-TweakSnapshot {
    <#
    .SYNOPSIS
        Saves the current values of everything the given tweaks change, so Restore-TweakSnapshot can put them back.

    .DESCRIPTION
        Reads, before a change is applied:
        - each registry value in the tweaks' registry entries, with its real type, or records it as missing, so the
          restore deletes it again;
        - the startup type of each service in their service entries;
        - the state (Enabled or Disabled) of each scheduled task in their ScheduledTask entries.
        A value that several tweaks change is read once. Services and tasks that do not exist on this PC are left out.
        Scripts (InvokeScript, UndoScript) cannot be saved: the snapshot lists the tweaks that run them, so the
        restore can say what it does not undo.

        The snapshot is written to %LOCALAPPDATA%\win11deb\history\<yyyy-MM-dd_HHmmss>.json. Only the newest 10
        snapshots are kept. Reads no controls, so it runs inside a background task.

    .PARAMETER TweakNames
        Keys in tweaks.json. Unknown keys are skipped.

    .PARAMETER Action
        What is about to change, shown in the snapshot list, e.g. "Run tweaks".

    .OUTPUTS
        The path of the snapshot file, or $null when the tweaks change nothing that can be saved.

    .EXAMPLE
        Save-TweakSnapshot -TweakNames @("DblTelemetry", "DblWifi") -Action "Run tweaks"
    #>
    param(
        [Parameter(Mandatory)][AllowEmptyCollection()][string[]]$TweakNames,
        [Parameter(Mandatory)][string]$Action
    )

    $registry = New-Object System.Collections.Generic.List[object]
    $services = New-Object System.Collections.Generic.List[object]
    $tasks = New-Object System.Collections.Generic.List[object]
    $tweaks = New-Object System.Collections.Generic.List[string]
    $scripts = New-Object System.Collections.Generic.List[string]
    $seen = @{}

    foreach ($tweakName in $TweakNames) {
        if ($sync.configs.tweaks.PSObject.Properties.Name -notcontains $tweakName) { continue }
        $tweak = $sync.configs.tweaks.$tweakName
        $fields = $tweak.PSObject.Properties.Name
        $tweaks.Add($tweakName)

        if (($fields -contains 'InvokeScript' -and $tweak.InvokeScript) -or ($fields -contains 'UndoScript' -and $tweak.UndoScript)) {
            $scripts.Add([string]$tweak.Content)
        }

        if ($fields -contains 'registry' -and $tweak.registry) {
            foreach ($regEntry in @($tweak.registry)) {
                if ($regEntry.PSObject.Properties.Name -contains 'ReadOnly' -and $regEntry.ReadOnly) { continue }   # the tweak never writes it
                $key = "registry|$($regEntry.Path)|$($regEntry.Name)".ToLowerInvariant()
                if ($seen.ContainsKey($key)) { continue }
                $seen[$key] = $true

                $record = [ordered]@{ Path = $regEntry.Path; Name = $regEntry.Name; Exists = $false; Type = $regEntry.Type; Value = $null }
                if ($regEntry.PSObject.Properties.Name -contains 'GroupPolicy' -and $regEntry.GroupPolicy) { $record.GroupPolicy = $true }
                # The registry API names the default value "", the registry provider "(Default)"
                $valueName = $regEntry.Name
                if ($valueName -eq '(Default)') { $valueName = '' }

                if (Test-Path -LiteralPath $regEntry.Path) {
                    try {
                        $item = Get-Item -LiteralPath $regEntry.Path -ErrorAction Stop
                        if (@($item.GetValueNames()) -contains $valueName) {
                            $record.Exists = $true
                            $record.Type = [string]$item.GetValueKind($valueName)
                            $record.Value = $item.GetValue($valueName, $null, [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
                        }
                    } catch {
                        Write-Warning "Snapshot: could not read $($regEntry.Path)\$($regEntry.Name), it is left out: $($_.Exception.Message)"
                        continue
                    }
                }
                $registry.Add([pscustomobject]$record)
            }
        }

        if ($fields -contains 'service' -and $tweak.service) {
            foreach ($svc in @($tweak.service)) {
                $key = "service|$($svc.Name)".ToLowerInvariant()
                if ($seen.ContainsKey($key)) { continue }
                $seen[$key] = $true

                $service = Get-Service -Name $svc.Name -ErrorAction SilentlyContinue
                if ($null -eq $service) { continue }
                $services.Add([pscustomobject]@{ Name = $svc.Name; StartupType = [string]$service.StartType })
            }
        }

        if ($fields -contains 'ScheduledTask' -and $tweak.ScheduledTask) {
            foreach ($taskEntry in @($tweak.ScheduledTask)) {
                $key = "task|$($taskEntry.Name)".ToLowerInvariant()
                if ($seen.ContainsKey($key)) { continue }
                $seen[$key] = $true

                # Same split into folder and leaf name as Set-ScheduledTaskState
                $taskName = Split-Path -Path $taskEntry.Name -Leaf
                $taskFolder = Split-Path -Path $taskEntry.Name -Parent
                $taskPath = "\"
                if (-not [string]::IsNullOrWhiteSpace($taskFolder)) { $taskPath = "\" + $taskFolder.Trim("\") + "\" }

                $task = Get-ScheduledTask -TaskPath $taskPath -TaskName $taskName -ErrorAction SilentlyContinue
                if (-not $task) { continue }
                $state = "Enabled"
                if ([string]$task.State -eq "Disabled") { $state = "Disabled" }
                $tasks.Add([pscustomobject]@{ Name = $taskEntry.Name; State = $state })
            }
        }
    }

    if (($registry.Count + $services.Count + $tasks.Count) -eq 0) {
        Write-Host "Snapshot: $Action changes nothing that can be saved, no snapshot written."
        return $null
    }

    $folder = Join-Path $env:LOCALAPPDATA "win11deb\history"
    try {
        if (-not (Test-Path -LiteralPath $folder)) { New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop | Out-Null }
    } catch {
        Write-Warning "Snapshot: could not create $folder, no snapshot written: $($_.Exception.Message)"
        return $null
    }

    $now = Get-Date
    $stamp = $now.ToString("yyyy-MM-dd_HHmmss")
    $path = Join-Path $folder "$stamp.json"
    $n = 2
    while (Test-Path -LiteralPath $path) {
        # Two changes in the same second (a switch, then a dropdown)
        $path = Join-Path $folder "$($stamp)_$n.json"
        $n++
    }

    $snapshot = [ordered]@{
        Version        = 1
        Created        = $now.ToString("yyyy-MM-ddTHH:mm:ss")
        Action         = $Action
        Tweaks         = $tweaks.ToArray()
        Scripts        = $scripts.ToArray()
        Registry       = $registry.ToArray()
        Services       = $services.ToArray()
        ScheduledTasks = $tasks.ToArray()
    }

    try {
        $snapshot | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
    } catch {
        Write-Warning "Snapshot: could not write $path : $($_.Exception.Message)"
        return $null
    }
    Write-Host "Snapshot saved: $path ($($registry.Count) registry values, $($services.Count) services, $($tasks.Count) scheduled tasks)" -ForegroundColor DarkGray

    # The time of the first tweak, kept once: the boot history (Get-BootHistory) compares the boots before and after it.
    # The snapshots cannot tell, because only the newest 10 are kept.
    $marker = Join-Path $env:LOCALAPPDATA "win11deb\first-tweak.txt"
    if (-not (Test-Path -LiteralPath $marker)) {
        try { Set-Content -LiteralPath $marker -Value $snapshot.Created -Encoding ASCII -ErrorAction Stop } catch {
            Write-Warning "Snapshot: could not write $marker : $($_.Exception.Message)"
        }
    }

    # Keep the newest 10
    $old = @(Get-ChildItem -LiteralPath $folder -Filter *.json -File | Sort-Object LastWriteTime -Descending | Select-Object -Skip 10)
    foreach ($file in $old) {
        try { Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop } catch {
            Write-Warning "Snapshot: could not remove the old snapshot $($file.Name): $($_.Exception.Message)"
        }
    }

    return $path
}
