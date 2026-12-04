function Update-VisualEffects {
    <#
    .SYNOPSIS
        Applies the visual effects saved in the registry to the running session.

    .DESCRIPTION
        Windows reads the visual effects (UserPreferencesMask, DragFullWindows and WindowMetrics\MinAnimate
        under HKCU:\Control Panel\Desktop) only when the user signs in. Writing them to the registry changes
        nothing in the running session, and Performance Options keeps showing the old settings until the
        next restart, because it shows the settings of the running session.

        This function reads the values from the registry and sets each one with SystemParametersInfo. That
        changes the running session and sends WM_SETTINGCHANGE, so open windows pick up the change. It does
        not write the registry. Call it after a tweak has written the values.

    .EXAMPLE
        Update-VisualEffects
    #>

    $desktopPath = 'HKCU:\Control Panel\Desktop'
    $metricsPath = 'HKCU:\Control Panel\Desktop\WindowMetrics'
    $SPI_SETDRAGFULLWINDOWS = 0x0025
    $SPI_SETANIMATION = 0x0049
    $SPIF_SENDCHANGE = 0x2

    # Bit N of UserPreferencesMask is the setting that SPI_GET 0x1000 + 2N reads and SPI_SET 0x1001 + 2N sets
    $maskEffects = @(
        @{ Bit = 1;  Name = 'Fade or slide menus into view' }                 # SPI_SETMENUANIMATION
        @{ Bit = 2;  Name = 'Slide open combo boxes' }                        # SPI_SETCOMBOBOXANIMATION
        @{ Bit = 3;  Name = 'Smooth-scroll list boxes' }                      # SPI_SETLISTBOXSMOOTHSCROLLING
        @{ Bit = 9;  Name = 'Fade menus instead of sliding them' }            # SPI_SETMENUFADE
        @{ Bit = 10; Name = 'Fade out menu items after clicking' }            # SPI_SETSELECTIONFADE
        @{ Bit = 11; Name = 'Fade or slide ToolTips into view' }              # SPI_SETTOOLTIPANIMATION
        @{ Bit = 12; Name = 'Fade ToolTips instead of sliding them' }         # SPI_SETTOOLTIPFADE
        @{ Bit = 13; Name = 'Show shadows under mouse pointer' }              # SPI_SETCURSORSHADOW
        @{ Bit = 18; Name = 'Show shadows under windows' }                    # SPI_SETDROPSHADOW
        @{ Bit = 31; Name = 'UI effects' }                                    # SPI_SETUIEFFECTS
        @{ Bit = 33; Name = 'Animate controls and elements inside windows' }  # SPI_SETCLIENTAREAANIMATION
    )

    Invoke-LoadNativeMethods -Type VisualEffects
    Write-Host "Applying the visual effects to the running session..."

    $desktop = Get-ItemProperty -Path $desktopPath -ErrorAction SilentlyContinue

    if ($desktop -and $desktop.PSObject.Properties.Name -contains 'UserPreferencesMask') {
        $mask = [byte[]]$desktop.UserPreferencesMask
        foreach ($effect in $maskEffects) {
            $byteIndex = $effect.Bit -shr 3
            if ($byteIndex -ge $mask.Length) { continue }

            # The new state goes in pvParam itself, not in a buffer it points to
            $enabled = ($mask[$byteIndex] -band (1 -shl ($effect.Bit -band 7))) -ne 0
            $action = [uint32](0x1001 + 2 * $effect.Bit)
            if (-not [VisualEffectsNative]::SystemParametersInfo($action, 0, [IntPtr][int]$enabled, $SPIF_SENDCHANGE)) {
                Write-Warning "Could not apply '$($effect.Name)' to the running session."
            }
        }
    } else {
        Write-Warning "$desktopPath\UserPreferencesMask was not found, so the visual effects in it were not applied."
    }

    # Show window contents while dragging: the new state goes in uiParam
    if ($desktop -and $desktop.PSObject.Properties.Name -contains 'DragFullWindows') {
        $dragFullWindows = [uint32]([int]$desktop.DragFullWindows -ne 0)
        if (-not [VisualEffectsNative]::SystemParametersInfo($SPI_SETDRAGFULLWINDOWS, $dragFullWindows, [IntPtr]::Zero, $SPIF_SENDCHANGE)) {
            Write-Warning "Could not apply 'Show window contents while dragging' to the running session."
        }
    }

    # Animate windows when minimizing and maximizing: the new state goes in an ANIMATIONINFO structure
    $metrics = Get-ItemProperty -Path $metricsPath -ErrorAction SilentlyContinue
    if ($metrics -and $metrics.PSObject.Properties.Name -contains 'MinAnimate') {
        $animation = New-Object VisualEffectsNative+ANIMATIONINFO
        $animation.cbSize = [uint32][System.Runtime.InteropServices.Marshal]::SizeOf($animation)
        $animation.iMinAnimate = [int]([int]$metrics.MinAnimate -ne 0)
        if (-not [VisualEffectsNative]::SystemParametersInfo($SPI_SETANIMATION, $animation.cbSize, [ref]$animation, $SPIF_SENDCHANGE)) {
            Write-Warning "Could not apply 'Animate windows when minimizing and maximizing' to the running session."
        }
    }
}
