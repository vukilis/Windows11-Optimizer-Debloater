function Get-ReliabilityHistory {
    <#
    .SYNOPSIS
        Reads the app crashes, blue screens and failed updates of the last days, grouped by kind and by source.

    .DESCRIPTION
        - App crashes ("Application Error" 1000), apps that stopped responding ("Application Hang" 1002) and failed
          updates (WindowsUpdateClient 20) come from Win32_ReliabilityRecords, the data of Reliability Monitor.
          That WMI query is slow (seconds), so this runs in a background task. When it fails or returns nothing
          (Windows collects the records with the \Microsoft\Windows\RAC\RacTask scheduled task, which can be off),
          the same events are read from the Application and System event logs instead.
        - Blue screens come from the BugCheck events (WER-SystemErrorReporting 1001) in the System log, grouped by
          stop code.
        Returns plain objects: Days, Source (where the app and update events came from), Total, and Groups, one per
        kind in a fixed order, each with Title, Count and Items (Name, Count, Last), most frequent first.

    .PARAMETER Days
        How many days back to read. Default 30.

    .EXAMPLE
        Get-ReliabilityHistory -Days 30
    #>
    param (
        [int]$Days = 30
    )

    $since = (Get-Date).AddDays(-$Days)
    $events = New-Object System.Collections.Generic.List[object]

    # Name of an app or update from an event message: the first "label: value" field, e.g. "Faulting application name: x.exe, ..."
    $nameFromMessage = {
        param($Message)
        $first = ("$Message" -split "`r?`n")[0]
        if ($first -match ':\s*([^,]+?)\s*(,|\.?$)') { return $Matches[1] }
        return $first
    }

    # 1. App crashes, hangs and failed updates from Reliability Monitor
    Assert-TaskNotCancelled
    Write-TaskProgress "Reading the reliability records" -Step 1 -Total 3
    $source = "Reliability Monitor"
    $records = $null
    try {
        $dmtf = $since.ToUniversalTime().ToString("yyyyMMddHHmmss.000000+000", [System.Globalization.CultureInfo]::InvariantCulture)
        $records = @(Get-CimInstance -ClassName Win32_ReliabilityRecords -Filter "TimeGenerated >= '$dmtf'" -ErrorAction Stop)
    } catch {
        Write-Warning "Cannot read Win32_ReliabilityRecords ($($_.Exception.Message)); reading the event logs instead."
    }

    if ($records -and $records.Count -gt 0) {
        foreach ($record in $records) {
            $category = switch ("$($record.SourceName)|$($record.EventIdentifier)") {
                "Application Error|1000" { "AppCrash" }
                "Application Hang|1002" { "AppHang" }
                "Microsoft-Windows-WindowsUpdateClient|20" { "UpdateFailed" }
                default { $null }
            }
            if (-not $category) { continue }

            $name = "$($record.ProductName)".Trim()
            if (-not $name) { $name = & $nameFromMessage $record.Message }
            $events.Add([PSCustomObject]@{ Category = $category; Name = $name; Time = [datetime]$record.TimeGenerated })
        }
    } else {
        $source = "the event logs"
        $queries = @(
            @{ Category = "AppCrash"; Filter = @{ LogName = "Application"; ProviderName = "Application Error"; Id = 1000; StartTime = $since } }
            @{ Category = "AppHang"; Filter = @{ LogName = "Application"; ProviderName = "Application Hang"; Id = 1002; StartTime = $since } }
            @{ Category = "UpdateFailed"; Filter = @{ LogName = "System"; ProviderName = "Microsoft-Windows-WindowsUpdateClient"; Id = 20; StartTime = $since } }
        )
        foreach ($query in $queries) {
            Assert-TaskNotCancelled
            $found = @()
            try {
                $found = @(Get-WinEvent -FilterHashtable $query.Filter -ErrorAction Stop)
            } catch {
                # "No events were found" is not a failure
                if ($_.FullyQualifiedErrorId -notlike "NoMatchingEventsFound*") {
                    Write-Warning "Cannot read the $($query.Filter.ProviderName) events: $($_.Exception.Message)"
                }
            }
            foreach ($entry in $found) {
                $name = $null
                if ($query.Category -ne "UpdateFailed" -and $entry.Properties.Count -gt 0) { $name = "$($entry.Properties[0].Value)".Trim() }
                if ($query.Category -eq "UpdateFailed" -and "$($entry.Message)" -match '^.*:\s*(.+?)\.?\s*$') { $name = $Matches[1] }
                if (-not $name) { $name = & $nameFromMessage $entry.Message }
                $events.Add([PSCustomObject]@{ Category = $query.Category; Name = $name; Time = $entry.TimeCreated })
            }
        }
    }

    # 2. Blue screens: the BugCheck events in the System log, by stop code
    Assert-TaskNotCancelled
    Write-TaskProgress "Reading the blue screen events" -Step 2 -Total 3
    $bugChecks = @()
    try {
        $bugChecks = @(Get-WinEvent -FilterHashtable @{ LogName = "System"; ProviderName = "Microsoft-Windows-WER-SystemErrorReporting"; Id = 1001; StartTime = $since } -ErrorAction Stop)
    } catch {
        if ($_.FullyQualifiedErrorId -notlike "NoMatchingEventsFound*") {
            Write-Warning "Cannot read the BugCheck events: $($_.Exception.Message)"
        }
    }
    foreach ($entry in $bugChecks) {
        $code = "Unknown stop code"
        if ("$($entry.Message)" -match '(0x[0-9a-fA-F]{8})') { $code = "Stop code $($Matches[1].ToLower())" }
        $events.Add([PSCustomObject]@{ Category = "BlueScreen"; Name = $code; Time = $entry.TimeCreated })
    }

    # 3. Group by kind, then by name
    Write-TaskProgress "Grouping the events" -Step 3 -Total 3
    $titles = [ordered]@{
        BlueScreen   = "Blue screens"
        AppCrash     = "App crashes"
        AppHang      = "Apps that stopped responding"
        UpdateFailed = "Failed updates"
    }
    $groups = @()
    foreach ($category in $titles.Keys) {
        $inCategory = @($events | Where-Object { $_.Category -eq $category })
        $items = @(
            $inCategory | Group-Object -Property Name | ForEach-Object {
                [PSCustomObject]@{
                    Name  = $_.Name
                    Count = $_.Count
                    Last  = ($_.Group | Sort-Object -Property Time -Descending | Select-Object -First 1).Time
                }
            } | Sort-Object -Property @{ Expression = "Count"; Descending = $true }, @{ Expression = "Last"; Descending = $true }
        )
        $groups += [PSCustomObject]@{ Category = $category; Title = $titles[$category]; Count = $inCategory.Count; Items = $items }
    }

    Write-Host "Reliability history (last $Days days, from $source): $($events.Count) event(s)."
    foreach ($group in $groups) { if ($group.Count -gt 0) { Write-Host "  $($group.Title): $($group.Count)" } }

    [PSCustomObject]@{
        Days   = $Days
        Source = $source
        Total  = $events.Count
        Groups = $groups
    }
}
