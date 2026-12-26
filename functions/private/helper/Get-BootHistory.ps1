function Get-BootHistory {
    <#
    .SYNOPSIS
        Reads how long the last full boots took, and which of them came after the first tweak.

    .DESCRIPTION
        Reads event 100 of the Microsoft-Windows-Diagnostics-Performance/Operational log, which Windows writes after
        each full boot: BootTime (until Windows settled), MainPathBootTime (until the desktop could be used) and
        BootPostBootTime (the rest), in milliseconds, and BootStartTime. A start from Fast startup or a resume from
        sleep is not a full boot, so it is not in the log.
        Returns the object of Measure-BootHistory, with Error added: $null, or why the log could not be read.
        Plain objects only, so it runs in a background task. The log needs administrator rights.

    .PARAMETER Count
        How many boots to read, newest first.

    .EXAMPLE
        Get-BootHistory -Count 20
    #>
    param(
        [int]$Count = 20
    )

    $errorText = $null
    $events = @()
    try {
        $events = @(Get-WinEvent -FilterHashtable @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } -MaxEvents $Count -ErrorAction Stop)
    } catch {
        # An empty log is not an error: there is just no boot to show
        if ("$($_.FullyQualifiedErrorId)" -notlike 'NoMatchingEventsFound*') { $errorText = $_.Exception.Message }
    }

    $boots = New-Object System.Collections.Generic.List[object]
    foreach ($record in $events) {
        $data = @{}
        try {
            foreach ($node in @(([xml]$record.ToXml()).Event.EventData.Data)) { $data[$node.GetAttribute('Name')] = $node.InnerText }
        } catch {
            Write-Warning "Boot history: could not read the boot event of $($record.TimeCreated): $($_.Exception.Message)"
            continue
        }
        if (-not $data.ContainsKey('BootTime') -or -not $data.ContainsKey('MainPathBootTime')) { continue }

        # BootStartTime is UTC with up to 9 decimals, more than DateTime reads; without it the event time counts
        $start = $record.TimeCreated
        if ($data.ContainsKey('BootStartTime')) {
            $text = $data['BootStartTime'] -replace '(\.\d{7})\d+', '$1'
            $parsed = [datetime]::MinValue
            if ([datetime]::TryParse($text, [System.Globalization.CultureInfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::RoundtripKind, [ref]$parsed)) {
                $start = $parsed.ToLocalTime()
            }
        }

        $postBoot = 0
        if ($data.ContainsKey('BootPostBootTime')) { $postBoot = [int]$data['BootPostBootTime'] }
        $boots.Add([PSCustomObject]@{
            Start            = $start
            BootTime         = [int]$data['BootTime']
            MainPathBootTime = [int]$data['MainPathBootTime']
            BootPostBootTime = $postBoot
        })
    }

    $result = Measure-BootHistory -Boots $boots.ToArray() -FirstTweak (Get-FirstTweakTime)
    $result | Add-Member -NotePropertyName Error -NotePropertyValue $errorText
    return $result
}
