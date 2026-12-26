function Invoke-DnsBenchmark {
    <#
    .SYNOPSIS
        The Test speed button of the DNS card: measures how fast each DNS provider in the list answers.

    .DESCRIPTION
        Measures the primary server of each provider (Get-DnsProviders) one after another in a background task
        (Measure-DnsServer), then lists the results on the card (Update-DnsBenchmarkView). Default and DHCP are one
        row: the DNS server the network hands out, left out when there is none. Changes no setting: Apply DNS does.

    .EXAMPLE
        Invoke-DnsBenchmark
    #>

    Start-BackgroundTask -Name "DNS speed test" -ScriptBlock {
        $servers = New-Object System.Collections.Generic.List[object]
        $dhcpServer = Get-DhcpDnsServer
        if ($dhcpServer) { $servers.Add([PSCustomObject]@{ Name = "Default / DHCP"; Server = $dhcpServer }) }
        foreach ($provider in (Get-DnsProviders).GetEnumerator()) {
            if ($provider.Value.Primary -eq "DHCP") { continue }
            $servers.Add([PSCustomObject]@{ Name = $provider.Key; Server = $provider.Value.Primary })
        }

        $results = New-Object System.Collections.Generic.List[object]
        for ($i = 0; $i -lt $servers.Count; $i++) {
            Assert-TaskNotCancelled
            $entry = $servers[$i]
            Write-TaskProgress "Testing $($entry.Name)" -Step ($i + 1) -Total $servers.Count
            $median = Measure-DnsServer -Server $entry.Server
            $results.Add([PSCustomObject]@{ Name = $entry.Name; Server = $entry.Server; Median = $median })
        }
        [PSCustomObject]@{ Results = $results.ToArray() }
    } -OnComplete {
        param($Task)
        if ($Task.Status -ne "Completed" -or -not $Task.Result) { return }
        Update-DnsBenchmarkView -Results $Task.Result.Results
    } | Out-Null
}
