function Initialize-WindowSize {
    <#
    .SYNOPSIS
        Fits the main window to the user's screen, sets its minimum size, and scales the content down
        only when the window is smaller than the minimum layout size.

    .DESCRIPTION
        Width and Height in MainWindow.xaml are the preferred size. The layout itself is responsive:
        cards reflow, every tab scrolls vertically, and Initialize-ResponsiveLayout collapses the
        sidebar and changes the number of app columns as the window narrows. It works down to
        $script:LayoutMinWidth x $script:LayoutMinHeight.

        This function:
          1. On SourceInitialized (the window handle exists, so the monitor and its DPI are known, but
             the window is not visible yet), reads the work area of the monitor the window opens on
             (the screen minus the taskbar). It sets MinWidth/MinHeight to the minimum layout size, or
             to the work area when the screen is even smaller. If the preferred size does not fit,
             width and height are each clamped to the work area and the window is centered there.
          2. On SizeChanged, scales the whole UI down uniformly, as a fallback, when the window is
             smaller than the minimum layout size. That only happens on very small screens. It never
             scales up.

        Call it once, before ShowDialog() (see closure.ps1).
    #>

    $script:LayoutMinWidth = 1000
    $script:LayoutMinHeight = 600
    $script:WindowContentScale = 1.0

    if ([double]::IsNaN($psform.Width) -or [double]::IsNaN($psform.Height)) {
        Write-Warning "MainWindow.xaml sets no Width/Height, so the window is not fitted to the screen."
        return
    }

    $psform.Add_SourceInitialized({
        # PresentationSource.FromVisual is still $null at this point, the HwndSource already exists
        $handle = [System.Windows.Interop.WindowInteropHelper]::new($psform).Handle
        if ($handle -eq [IntPtr]::Zero) { return }
        $source = [System.Windows.Interop.HwndSource]::FromHwnd($handle)
        if (-not $source) { return }

        # Work area of the monitor the window opens on, converted from pixels to WPF units
        $area = [System.Windows.Forms.Screen]::FromHandle($handle).WorkingArea
        $fromDevice = $source.CompositionTarget.TransformFromDevice
        $topLeft = $fromDevice.Transform([System.Windows.Point]::new($area.Left, $area.Top))
        $bottomRight = $fromDevice.Transform([System.Windows.Point]::new($area.Right, $area.Bottom))
        $areaWidth = $bottomRight.X - $topLeft.X
        $areaHeight = $bottomRight.Y - $topLeft.Y

        $psform.MinWidth = [Math]::Min($script:LayoutMinWidth, $areaWidth)
        $psform.MinHeight = [Math]::Min($script:LayoutMinHeight, $areaHeight)

        # Free space left between the window and each edge of the work area, when the window is clamped
        $gap = 10
        $maxWidth = [Math]::Max($psform.MinWidth, $areaWidth - 2 * $gap)
        $maxHeight = [Math]::Max($psform.MinHeight, $areaHeight - 2 * $gap)
        if ($psform.Width -le $maxWidth -and $psform.Height -le $maxHeight) { return }

        $width = [Math]::Min($psform.Width, $maxWidth)
        $height = [Math]::Min($psform.Height, $maxHeight)
        $psform.Width = $width
        $psform.Height = $height
        $psform.Left = $topLeft.X + ($areaWidth - $width) / 2
        $psform.Top = $topLeft.Y + ($areaHeight - $height) / 2
    })

    $psform.Add_SizeChanged({
        # Room the grid gets: the window minus the margin Invoke-MaxButton adds when maximized
        $margin = $wpf_MainGrid.Margin
        $width = $psform.ActualWidth - $margin.Left - $margin.Right
        $height = $psform.ActualHeight - $margin.Top - $margin.Bottom
        if ($width -le 0 -or $height -le 0) { return }

        $scale = [Math]::Min(1.0, [Math]::Min($width / $script:LayoutMinWidth, $height / $script:LayoutMinHeight))
        if ([Math]::Abs($scale - $script:WindowContentScale) -lt 0.001) { return }
        $script:WindowContentScale = $scale

        if ($scale -ge 1.0) {
            # No transform at full size, so text stays sharp
            $wpf_MainGrid.LayoutTransform = [System.Windows.Media.Transform]::Identity
        } else {
            $wpf_MainGrid.LayoutTransform = [System.Windows.Media.ScaleTransform]::new($scale, $scale)
        }
    })
}
