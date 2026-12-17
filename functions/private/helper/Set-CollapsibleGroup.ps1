function Set-CollapsibleGroup {
    <#
    .SYNOPSIS
        Shows or hides the body of a collapsible group and turns its arrow: up when it is open, down when it is folded.

    .DESCRIPTION
        Changes only what the window shows, not the group's Collapsed state: Invoke-SearchFilter unfolds a folded
        group while the search box holds text. UI thread only.

    .PARAMETER Group
        An entry of $script:CollapsibleGroups (see Initialize-CollapsibleGroups).

    .PARAMETER Expanded
        True to show the body, false to hide it.

    .EXAMPLE
        Set-CollapsibleGroup -Group $script:CollapsibleGroups[0] -Expanded $false
    #>
    param(
        [Parameter(Mandatory)][object]$Group,
        [Parameter(Mandatory)][bool]$Expanded
    )

    if ($Expanded) {
        $Group.Body.Visibility = [System.Windows.Visibility]::Visible
    }
    else {
        $Group.Body.Visibility = [System.Windows.Visibility]::Collapsed
    }
    if ($Group.Arrow) {
        $angle = 180
        if ($Expanded) { $angle = 0 }
        $Group.Arrow.RenderTransform = [System.Windows.Media.RotateTransform]::new($angle)
    }
}
