function Update-StartupCount {
    <#
    .SYNOPSIS
        Shows how many startup apps are on in the badge of the STARTUP tab, as "On: 5 of 12".

    .DESCRIPTION
        Counts $script:StartupEntries, which Update-StartupList fills and Invoke-StartupToggle keeps up to date.
        UI thread only.

    .EXAMPLE
        Update-StartupCount
    #>

    if (-not $wpf_StartupCount) { return }
    $entries = @($script:StartupEntries)
    $on = @($entries | Where-Object { $_.Enabled }).Count
    $wpf_StartupCount.Content = "On: $on of $($entries.Count)"
}
