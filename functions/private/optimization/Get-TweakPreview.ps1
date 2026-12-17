function Get-TweakPreview {
    <#
    .SYNOPSIS
        Lists what the given tweaks would change when applied, without changing anything.

    .DESCRIPTION
        Reads only the tweaks.json entries, never the system. For each tweak it returns one plain object:
        - Name: the tweak key; Content: its label; RequiresRestart: $true when the entry says so.
        - Changes: one object per change, with Kind (Registry, Service, ScheduledTask, Firewall or Script)
          and Text, in the order Run tweaks applies them.
        A registry value of "<RemoveEntry>" is listed as a deletion. A script is listed by its first line and
        its line count, not its whole body. Unknown tweak names are skipped. Safe to call in a background task.

    .PARAMETER TweakNames
        The tweaks.json keys to preview, in the order they would run.

    .PARAMETER Tweaks
        The parsed tweaks.json object. Defaults to $sync.configs.tweaks.

    .EXAMPLE
        Get-TweakPreview -TweakNames "DblTelemetry","DblWifi"
    #>
    param(
        [string[]]$TweakNames = @(),
        $Tweaks
    )

    if (-not $PSBoundParameters.ContainsKey('Tweaks')) { $Tweaks = $sync.configs.tweaks }

    # Reads an optional property under StrictMode
    $getField = {
        param($Object, [string]$Field)
        if ($null -ne $Object -and $Object.PSObject.Properties.Name -contains $Field) { $Object.$Field } else { $null }
    }

    foreach ($name in $TweakNames) {
        if (-not ($Tweaks.PSObject.Properties.Name -contains $name)) { continue }
        $tweak = $Tweaks.$name
        $changes = New-Object System.Collections.Generic.List[object]

        foreach ($task in @(& $getField $tweak 'ScheduledTask')) {
            if ($null -eq $task) { continue }
            $changes.Add([PSCustomObject]@{
                Kind = "ScheduledTask"
                Text = "$(& $getField $task 'Name') -> $(& $getField $task 'State')"
            })
        }

        foreach ($regEntry in @(& $getField $tweak 'registry')) {
            if ($null -eq $regEntry) { continue }
            $path = & $getField $regEntry 'Path'
            $valueName = & $getField $regEntry 'Name'
            $value = & $getField $regEntry 'Value'
            $type = & $getField $regEntry 'Type'
            $fullName = if ($valueName) { "$path\$valueName" } else { "$path" }
            if ("$value" -eq "<RemoveEntry>") {
                $text = "Delete $fullName"
            } else {
                $text = "$fullName = $value"
                if ($type) { $text += " ($type)" }
            }
            $changes.Add([PSCustomObject]@{ Kind = "Registry"; Text = $text })
        }

        foreach ($script in @(& $getField $tweak 'InvokeScript')) {
            if ($null -eq $script) { continue }
            $lines = @("$script" -split "`r?`n" | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            if ($lines.Count -eq 0) { continue }
            $first = $lines[0]
            if ($first.Length -gt 90) { $first = $first.Substring(0, 87) + "..." }
            $text = $first
            if ($lines.Count -gt 1) { $text += " (+$($lines.Count - 1) more lines)" }
            $changes.Add([PSCustomObject]@{ Kind = "Script"; Text = $text })
        }

        foreach ($service in @(& $getField $tweak 'service')) {
            if ($null -eq $service) { continue }
            $changes.Add([PSCustomObject]@{
                Kind = "Service"
                Text = "$(& $getField $service 'Name') -> $(& $getField $service 'StartupType')"
            })
        }

        foreach ($fw in @(& $getField $tweak 'firewall')) {
            if ($null -eq $fw) { continue }
            $changes.Add([PSCustomObject]@{
                Kind = "Firewall"
                Text = "$(& $getField $fw 'Action') group '$(& $getField $fw 'Group')' on profile $(& $getField $fw 'Profile')"
            })
        }

        [PSCustomObject]@{
            Name            = $name
            Content         = "$(& $getField $tweak 'Content')"
            RequiresRestart = [bool](& $getField $tweak 'RequiresRestart')
            Changes         = $changes.ToArray()
        }
    }
}
