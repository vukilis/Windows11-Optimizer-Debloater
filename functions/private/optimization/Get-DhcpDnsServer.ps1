function Get-DhcpDnsServer {
    <#
    .SYNOPSIS
        Returns the first DNS server the network hands out by DHCP, or $null.

    .DESCRIPTION
        Reads DhcpNameServer of the adapter with the best default route. Windows keeps that value also while a DNS
        provider is set by hand, so it is what the Default and DHCP choices of the DNS card go back to.

    .EXAMPLE
        Get-DhcpDnsServer
    #>

    $routes = @(Get-NetRoute -DestinationPrefix "0.0.0.0/0" -ErrorAction SilentlyContinue | Sort-Object { $_.RouteMetric + $_.InterfaceMetric })
    foreach ($route in $routes) {
        $adapter = Get-NetAdapter -InterfaceIndex $route.InterfaceIndex -ErrorAction SilentlyContinue
        if (-not $adapter) { continue }
        $key = "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\$($adapter.InterfaceGuid)"
        $item = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if (-not $item -or $item.PSObject.Properties.Name -notcontains "DhcpNameServer") { continue }
        $servers = @("$($item.DhcpNameServer)" -split "[ ,]+" | Where-Object { $_ })
        if ($servers.Count -gt 0) { return $servers[0] }
    }
    return $null
}
