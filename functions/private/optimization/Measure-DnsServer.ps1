function Measure-DnsServer {
    <#
    .SYNOPSIS
        Measures a DNS server: the median response time in milliseconds, or $null when it does not answer.

    .DESCRIPTION
        Looks up each domain once without counting it, so the server has it in its cache, then a few rounds more.
        The result is the median of those rounds. A server that answers fewer than half of the queries counts as not
        answering. After two failed queries with no answer at all it gives up, so a dead server costs two timeouts.

    .PARAMETER Server
        The IP address of the DNS server.

    .PARAMETER Domains
        The domains to look up.

    .PARAMETER Rounds
        How many counted rounds.

    .EXAMPLE
        Measure-DnsServer -Server 9.9.9.9
    #>
    param(
        [Parameter(Mandatory)][string]$Server,
        [string[]]$Domains = @("google.com", "microsoft.com", "github.com", "wikipedia.org"),
        [int]$Rounds = 4
    )

    $times = New-Object System.Collections.Generic.List[double]
    $answered = $false
    $failed = 0
    for ($round = 0; $round -le $Rounds; $round++) {
        foreach ($domain in $Domains) {
            $time = Get-DnsResponseTime -Server $Server -Domain $domain
            if ($null -eq $time) {
                $failed++
                if (-not $answered -and $failed -ge 2) { return $null }
                continue
            }
            $answered = $true
            if ($round -gt 0) { $times.Add($time) }   # round 0 only fills the server's cache
        }
    }

    if ($times.Count -eq 0 -or $times.Count -lt ($Rounds * $Domains.Count / 2)) { return $null }
    $sorted = @($times | Sort-Object)
    $middle = [int][math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return $sorted[$middle] }
    return ($sorted[$middle - 1] + $sorted[$middle]) / 2
}
