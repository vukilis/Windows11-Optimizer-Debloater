function Initialize-FontScale {
    <#
    .SYNOPSIS
        Connects the Text size flyout in the title bar: its slider scales the text of the whole window as it moves.

    .DESCRIPTION
        FontSizeButton opens FontSizePopup (MainWindow.xaml binds the flyout's IsOpen to the button).
        - Moving FontSizeSlider calls Set-FontScale and shows the size in percent in FontSizeValue.
        - FontSizeReset (see $script:ButtonActions) sets the slider back to 100 %. It is disabled at 100 %.
        - When the flyout opens it focuses the slider, so the arrow keys change the size at once. Esc closes it.

        Call it once, before ShowDialog() (see closure.ps1). UI thread only.
    #>

    # A MainWindow.xaml from before the Text size flyout has no slider: its text keeps the design size
    $slider = Get-Variable -Name wpf_FontSizeSlider -ValueOnly -ErrorAction Ignore
    if (-not $slider) { return }

    $slider.Add_ValueChanged({
        param($source, $e)
        $percent = [int][Math]::Round($e.NewValue)
        $wpf_FontSizeValue.Text = "$percent%"
        $wpf_FontSizeReset.IsEnabled = ($percent -ne 100)
        Set-FontScale -Scale ($percent / 100)
    })

    $wpf_FontSizePopup.Add_Opened({
        $wpf_FontSizeSlider.Focus() | Out-Null
    })

    $wpf_FontSizePopup.Add_KeyDown({
        param($source, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::Escape) {
            $wpf_FontSizePopup.IsOpen = $false
            $e.Handled = $true
        }
    })

    # Mouse events in the flyout bubble up to the title bar. Stop them here, or a click on an empty part of the
    # flyout would drag the window (the window's MouseLeftButtonDown) or maximize it on a double click.
    $wpf_FontSizePopup.Add_MouseLeftButtonDown({
        param($source, $e)
        $e.Handled = $true
    })
}
