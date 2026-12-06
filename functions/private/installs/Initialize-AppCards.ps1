function Initialize-AppCards {
    <#
    .SYNOPSIS
        Finishes the app cards on the INSTALL tab once the window has shown: each card gets its icon (Set-AppCardIcon)
        and a tooltip that starts with its whole name, a batch at a time.

    .DESCRIPTION
        closure.ps1 creates the cards before the window shows and lists them in $script:PendingAppCards. Decoding some
        280 icons takes a few hundred milliseconds, so it starts after the first render (the window's ContentRendered
        event) instead of delaying the window. Each call handles up to 40 cards, then queues the next call at Background
        priority, so the window keeps answering input between batches.
        The card shows its name on one line and trims a long one, so the tooltip, until now the description only,
        gets the whole name in front of it. UI thread only.
    #>

    $batch = [Math]::Min(40, $script:PendingAppCards.Count)
    for ($i = 0; $i -lt $batch; $i++) {
        $card = $script:PendingAppCards[$i]

        $tip = [System.Windows.Controls.TextBlock]::new()
        $tip.TextWrapping = [System.Windows.TextWrapping]::Wrap
        $tipName = [System.Windows.Documents.Run]::new("$($card.Program.content)")
        $tipName.FontWeight = [System.Windows.FontWeights]::SemiBold
        $tip.Inlines.Add($tipName)
        $tip.Inlines.Add([System.Windows.Documents.LineBreak]::new())
        $tip.Inlines.Add([System.Windows.Documents.Run]::new("$($card.Program.description)"))
        $card.CheckBox.ToolTip = $tip

        Set-AppCardIcon -CheckBox $card.CheckBox -Program $card.Program
    }
    $script:PendingAppCards.RemoveRange(0, $batch)

    if ($script:PendingAppCards.Count -gt 0) {
        $null = $psform.Dispatcher.BeginInvoke([System.Windows.Threading.DispatcherPriority]::Background, [Action]{ Initialize-AppCards })
    }
}
