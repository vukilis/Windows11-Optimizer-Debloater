Function Invoke-ApplyDNS {
    <#

    .SYNOPSIS
        Applies DNS settings based on the selected provider in the UI.

    #>
    param(
        [string]$Provider
    )

    $dnsMap = Get-DnsProviders

    if (-not $dnsMap.Contains($Provider)) {
        Write-Warning "Unknown DNS provider: $Provider"
        return
    }

    $dns = $dnsMap[$Provider]
    $adapters = Get-NetAdapter | Where-Object { $_.Status -eq "Up" }

    foreach ($adapter in $adapters) {
        Write-Host "Setting DNS on $($adapter.Name) to $Provider" -ForegroundColor Yellow
        if ($dns.Primary -eq "DHCP") {
            Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ResetServerAddresses
        } else {
            Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses @($dns.Primary, $dns.Secondary)
        }
    }

    Write-Host "DNS settings applied successfully." -ForegroundColor Green
}
