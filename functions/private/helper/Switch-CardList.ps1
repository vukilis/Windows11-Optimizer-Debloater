function Switch-CardList {
    <#
    .SYNOPSIS
        The Hide / Show button in the header of a card with a loaded list (Reliability history, Boot time history).

    .DESCRIPTION
        Hides the list so it takes no room, or shows it again, without reading it again. The button then reads Show
        or Hide. A new load shows the list and resets the button (Reset). UI thread only.

    .PARAMETER List
        The list element of the card, such as $wpf_BootHistoryList.

    .PARAMETER Button
        The Hide / Show button of the card.

    .PARAMETER Reset
        After a load: show the button when the list has rows, with the label Hide.

    .EXAMPLE
        Switch-CardList -List $wpf_BootHistoryList -Button $wpf_BootHistoryHide
    #>
    param(
        [Parameter(Mandatory)][System.Windows.FrameworkElement]$List,
        [Parameter(Mandatory)][System.Windows.Controls.Button]$Button,
        [switch]$Reset
    )

    if ($Reset) {
        $Button.Content = "Hide"
        $Button.ToolTip = "Hide the list. Show brings it back without loading it again."
        $Button.Visibility = $List.Visibility   # the view collapses the list when there is nothing to show
        return
    }

    if ($List.Visibility -eq "Visible") {
        $List.Visibility = "Collapsed"
        $Button.Content = "Show"
        $Button.ToolTip = "Show the list again"
    } else {
        $List.Visibility = "Visible"
        $Button.Content = "Hide"
        $Button.ToolTip = "Hide the list. Show brings it back without loading it again."
    }
}
