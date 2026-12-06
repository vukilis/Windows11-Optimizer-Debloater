Function Open-Link {
    <#
    .SYNOPSIS
        Function that opens a url link
        Open-Link -Uri $navigateUriGit
    #>

    param($Uri)

    try {
        Start-Process $Uri -ErrorAction Stop
    }
    catch {
        Write-Warning "Error opening link $($Uri): $($_.Exception.Message)"
    }
}

$wpf_GitHubHyperlink.Add_Click({
    <#
    .SYNOPSIS
        Open GitHub page link
    #>
    $GitHubHyperlink = $psform.FindName("GitHubHyperlink")
    $navigateUriGit = Get-NavigateUri -hyperlink $GitHubHyperlink
    Open-Link -Uri $navigateUriGit
})

$wpf_WebsiteHyperlink.Add_Click({
    <#
    .SYNOPSIS
        Open Website link
    #>
    $WebsiteHyperlink = $psform.FindName("WebsiteHyperlink")
    $navigateUriSite = Get-NavigateUri -hyperlink $WebsiteHyperlink
    Open-Link -Uri $navigateUriSite
})

$wpf_VersionHyperlink.Add_Click({
    <#
    .SYNOPSIS
        Open the GitHub page of the latest release (see Initialize-LatestRelease)
    #>
    Open-Link -Uri (Get-NavigateUri -hyperlink $wpf_VersionHyperlink)
})

