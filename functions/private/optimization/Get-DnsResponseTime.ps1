function Get-DnsResponseTime {
    <#
    .SYNOPSIS
        Sends one DNS query to a server and returns the response time in milliseconds, or $null when it does not answer.

    .DESCRIPTION
        Asks for the A record of a domain over UDP, port 53. Resolve-DnsName is not used: with a server that does not
        answer it takes about 7 seconds per query, even with -QuickTimeout, and its own overhead is part of the time.
        Only a reply to this query without an error code counts as an answer. Changes nothing on the system.

    .PARAMETER Server
        The IP address of the DNS server.

    .PARAMETER Domain
        The domain to look up.

    .PARAMETER TimeoutMs
        How long to wait for the answer.

    .PARAMETER Port
        The UDP port of the server (the Pester test uses a local one).

    .EXAMPLE
        Get-DnsResponseTime -Server 1.1.1.1 -Domain github.com
    #>
    param(
        [Parameter(Mandatory)][string]$Server,
        [Parameter(Mandatory)][string]$Domain,
        [int]$TimeoutMs = 1000,
        [int]$Port = 53
    )

    # Header: random id, recursion desired, one question. Question: the name as length-prefixed labels, type A, class IN.
    $id = Get-Random -Minimum 0 -Maximum 65536
    $query = New-Object System.Collections.Generic.List[byte]
    $query.AddRange([byte[]]@([math]::Floor($id / 256), ($id % 256), 1, 0, 0, 1, 0, 0, 0, 0, 0, 0))
    foreach ($label in $Domain.Trim(".").Split(".")) {
        $bytes = [System.Text.Encoding]::ASCII.GetBytes($label)
        $query.Add([byte]$bytes.Length)
        $query.AddRange([byte[]]$bytes)
    }
    $query.AddRange([byte[]]@(0, 0, 1, 0, 1))
    $packet = $query.ToArray()

    $client = $null
    try {
        $address = [System.Net.IPAddress]::Parse($Server)
        $client = New-Object System.Net.Sockets.UdpClient($address.AddressFamily)
        $client.Client.ReceiveTimeout = $TimeoutMs
        $client.Connect($address, $Port)
        $remote = New-Object System.Net.IPEndPoint([System.Net.IPAddress]::Any, 0)

        $watch = [System.Diagnostics.Stopwatch]::StartNew()
        [void]$client.Send($packet, $packet.Length)
        $reply = $client.Receive([ref]$remote)
        $elapsed = $watch.Elapsed.TotalMilliseconds

        $isAnswer = $reply.Length -ge 12 -and $reply[0] -eq $packet[0] -and $reply[1] -eq $packet[1] -and
            ($reply[2] -band 0x80) -and (($reply[3] -band 0x0F) -eq 0)
        if ($isAnswer) { return $elapsed }
        return $null
    } catch {
        Write-Verbose "$Server did not answer for ${Domain}: $_"   # a timeout is a result here, not an error
        return $null
    } finally {
        if ($client) { $client.Close() }
    }
}
