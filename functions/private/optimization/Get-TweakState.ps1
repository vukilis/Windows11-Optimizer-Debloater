function Get-TweakState {
    <#
    .SYNOPSIS
        Says whether a tweak of tweaks.json is applied on this PC, and how much of it.

    .DESCRIPTION
        Compares everything the tweak sets with the system. It reads only, and touches no controls, so it runs in a
        background task. Returns an object with Name, Matched, Total and State:
        - Applied: everything that could be compared matches;
        - Partial: some of it matches (Matched of Total);
        - NotApplied: nothing matches;
        - Unknown: there is nothing to compare.

        What counts:
        - registry: each value. "<RemoveEntry>" matches when the value is missing. An entry whose Value equals its
          OriginalValue is left out, because it matches on an untouched Windows too;
        - service: the startup type of each service. Services this PC does not have are left out;
        - ScheduledTask: each task, Disabled or not. Tasks this PC does not have are left out;
        - DetectScript (optional): counts as one more setting: $true applied, $false not applied. When it returns
          nothing, or fails, it is left out. Tweaks that only run a script need it, or their state is Unknown.

    .PARAMETER TweakName
        The key in tweaks.json.

    .PARAMETER Tweaks
        The tweaks object. Default: $sync.configs.tweaks.

    .EXAMPLE
        (Get-TweakState -TweakName "DblTelemetry").State
    #>
    param(
        [Parameter(Mandatory)][string]$TweakName,
        [object]$Tweaks
    )

    if (-not $Tweaks) { $Tweaks = $sync.configs.tweaks }
    $tweak = $Tweaks.$TweakName
    $fields = @($tweak.PSObject.Properties.Name)
    $matched = 0
    $total = 0

    if ($fields -contains 'registry' -and $tweak.registry) {
        foreach ($entry in @($tweak.registry)) {
            $expected = "$($entry.Value)"
            if ($entry.PSObject.Properties.Name -contains 'OriginalValue' -and $expected -eq "$($entry.OriginalValue)") { continue }

            $actual = Get-RegistryEntryValue -Path $entry.Path -Name $entry.Name
            if ($null -eq $actual) { continue }    # no access

            $total++
            if ($expected -eq "<RemoveEntry>") {
                if (-not $actual.Exists) { $matched++ }
            } elseif ($actual.Exists -and "$($actual.Value)" -eq $expected) {
                $matched++
            }
        }
    }

    if ($fields -contains 'service' -and $tweak.service) {
        foreach ($entry in @($tweak.service)) {
            $service = @(Get-Service -Name $entry.Name -ErrorAction SilentlyContinue) | Select-Object -First 1
            if (-not $service -or "$($service.StartType)" -eq "") { continue }

            $total++
            if ("$($service.StartType)" -eq "$($entry.StartupType)") { $matched++ }
        }
    }

    if ($fields -contains 'ScheduledTask' -and $tweak.ScheduledTask) {
        foreach ($entry in @($tweak.ScheduledTask)) {
            # Same split into folder and leaf name as Set-ScheduledTaskState
            $leaf = Split-Path -Path $entry.Name -Leaf
            $folder = Split-Path -Path $entry.Name -Parent
            $path = "\"
            if (-not [string]::IsNullOrWhiteSpace($folder)) { $path = "\" + $folder.Trim("\") + "\" }

            $task = @(Get-ScheduledTask -TaskPath $path -TaskName $leaf -ErrorAction SilentlyContinue) | Select-Object -First 1
            if (-not $task) { continue }

            # An enabled task reads Ready, Running or Queued
            $total++
            if (("$($task.State)" -eq "Disabled") -eq ("$($entry.State)" -eq "Disabled")) { $matched++ }
        }
    }

    if ($fields -contains 'DetectScript' -and $tweak.DetectScript) {
        $answer = @(Invoke-Scripts -Name $tweak.Content -Script ([string]$tweak.DetectScript)) | Select-Object -Last 1
        if ($answer -is [bool]) {
            $total++
            if ($answer) { $matched++ }
        }
    }

    $state = "Partial"
    if ($total -eq 0) { $state = "Unknown" }
    elseif ($matched -eq $total) { $state = "Applied" }
    elseif ($matched -eq 0) { $state = "NotApplied" }

    return [PSCustomObject]@{ Name = $TweakName; State = $state; Matched = $matched; Total = $total }
}
