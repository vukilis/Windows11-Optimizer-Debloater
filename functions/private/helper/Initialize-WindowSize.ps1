function Initialize-WindowSize {
    <#
    .SYNOPSIS
        Fits the main window to the user's screen and scales the content so it always fits the window.

    .DESCRIPTION
        Width and Height in MainWindow.xaml are the design size: the size at which the whole UI fits.
        On a small screen (a 1366x768 laptop, or 1920x1080 at 150% scaling) that size is larger than
        the screen, so this function:
          1. Shrinks the window to the work area (the screen minus the taskbar) of the monitor it
             opens on, and centers it there. Width and height shrink by the same factor, so the
             window keeps the proportions of the design size. This runs in SourceInitialized: the
             window handle exists, so the monitor and its DPI are known, but the window is not
             visible yet.
          2. Scales the whole UI down uniformly whenever the window is smaller than the design size,
             so everything stays visible instead of being cut off. It never scales up: on large
             screens and when maximized, the layout stretches as before.

        Call it once, before ShowDialog() (see closure.ps1).
    #>

    $script:WindowDesignWidth  = $psform.Width
    $script:WindowDesignHeight = $psform.Height
    $script:WindowContentScale = 1.0

    if ([double]::IsNaN($script:WindowDesignWidth) -or [double]::IsNaN($script:WindowDesignHeight)) {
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

        # Shrink width and height by the same factor, so the window keeps the design proportions
        $gap = 10   # free space left between the window and each edge of the work area
        $fit = [Math]::Min(($areaWidth - 2 * $gap) / $script:WindowDesignWidth, ($areaHeight - 2 * $gap) / $script:WindowDesignHeight)
        if ($fit -ge 1.0) { return }

        $width = $script:WindowDesignWidth * $fit
        $height = $script:WindowDesignHeight * $fit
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

        $scale = [Math]::Min(1.0, [Math]::Min($width / $script:WindowDesignWidth, $height / $script:WindowDesignHeight))
        if ([Math]::Abs($scale - $script:WindowContentScale) -lt 0.001) { return }
        $script:WindowContentScale = $scale

        if ($scale -ge 1.0) {
            # No transform at full size, so rendering stays exactly as before
            $wpf_MainGrid.LayoutTransform = [System.Windows.Media.Transform]::Identity
        } else {
            $wpf_MainGrid.LayoutTransform = [System.Windows.Media.ScaleTransform]::new($scale, $scale)
        }
    })
}
