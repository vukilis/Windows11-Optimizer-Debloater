function Update-LatestRelease {
    <#
    .SYNOPSIS
        Puts the latest GitHub release in the Version row of the About page, once the request has finished.

    .DESCRIPTION
        Runs on each tick of the timer that Initialize-LatestRelease starts. While the request still runs it
        does nothing. When the request has finished it stops the timer, releases the HttpClient and, if
        GitHub answered, shows the release name and links to the release page. UI thread only.
    #>

    $request = $script:LatestReleaseRequest
    if (-not $request -or -not $request.IsCompleted) { return }

    $script:LatestReleaseTimer.Stop()
    $script:LatestReleaseRequest = $null
    if ($script:LatestReleaseClient) {
        $script:LatestReleaseClient.Dispose()
        $script:LatestReleaseClient = $null
    }

    if ($request.Status -ne [System.Threading.Tasks.TaskStatus]::RanToCompletion) {
        $reason = "the request timed out"
        if ($request.Exception) { $reason = $request.Exception.GetBaseException().Message }
        Write-Warning "Could not check the latest release on GitHub: $reason"
        return
    }

    try {
        $release = $request.Result | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        Write-Warning "Could not read the latest release from GitHub: $($_.Exception.Message)"
        return
    }

    $properties = $release.PSObject.Properties.Name
    if ($properties -notcontains 'tag_name' -or -not $release.tag_name) {
        Write-Warning "GitHub did not return a latest release."
        return
    }

    # Releases are named "Release YYYY.MM.DD" and tagged "YYYY.MM.DD"
    $name = "Release $($release.tag_name)"
    if ($properties -contains 'name' -and $release.name) { $name = $release.name }

    $uri = "https://github.com/$($script:GitHubRepository)/releases/tag/$($release.tag_name)"
    if ($properties -contains 'html_url' -and $release.html_url) { $uri = $release.html_url }

    $wpf_VersionHyperlink.Inlines.Clear()
    $wpf_VersionHyperlink.Inlines.Add($name)
    $wpf_VersionHyperlink.NavigateUri = [Uri]$uri
}
