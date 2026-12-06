function Initialize-LatestRelease {
    <#
    .SYNOPSIS
        Shows the latest GitHub release in the Version row of the About page.

    .DESCRIPTION
        The row first reads "Latest release" and links to the releases/latest page, which always opens
        the newest release. The function then asks the GitHub API for the latest release without waiting
        for the answer (HttpClient), and a DispatcherTimer checks every 250 ms whether it has arrived.
        Update-LatestRelease then puts the release name ("Release 2026.12.05") and its page in the row.
        If the request fails, the row keeps the releases/latest link.

        No PowerShell code runs off the UI thread: the request runs inside .NET, and the timer ticks
        on the UI thread. Call it once, before ShowDialog() (see closure.ps1). UI thread only.
    #>

    $wpf_VersionHyperlink.Inlines.Clear()
    $wpf_VersionHyperlink.Inlines.Add("Latest release")
    $wpf_VersionHyperlink.NavigateUri = [Uri]"https://github.com/$($script:GitHubRepository)/releases/latest"

    try {
        Add-Type -AssemblyName System.Net.Http -ErrorAction Stop
        # GitHub only accepts TLS 1.2 or later, which Windows PowerShell 5.1 may not offer by default
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

        $client = New-Object System.Net.Http.HttpClient
        $client.Timeout = [TimeSpan]::FromSeconds(10)
        # The GitHub API refuses requests without a User-Agent
        $client.DefaultRequestHeaders.UserAgent.ParseAdd("win11deb")
        $client.DefaultRequestHeaders.Accept.ParseAdd("application/vnd.github+json")

        $script:LatestReleaseClient = $client
        $script:LatestReleaseRequest = $client.GetStringAsync("https://api.github.com/repos/$($script:GitHubRepository)/releases/latest")
    }
    catch {
        Write-Warning "Could not check the latest release on GitHub: $($_.Exception.Message)"
        return
    }

    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(250)
    $timer.Add_Tick({ Update-LatestRelease })
    $timer.Start()
    $script:LatestReleaseTimer = $timer

    $psform.Add_Closed({ if ($script:LatestReleaseTimer) { $script:LatestReleaseTimer.Stop() } })
}
