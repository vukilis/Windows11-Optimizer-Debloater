function Set-FontScale {
    <#
    .SYNOPSIS
        Scales every text size in the window. UI thread only.

    .DESCRIPTION
        MainWindow.xaml keeps its text sizes in Double resources whose names start with FontSize or LineHeight
        (the text size tokens), and every element refers to them with DynamicResource. This sets each token to its
        design value times Scale, so the open window lays itself out again with the new sizes at once.

        The first call keeps the design values, so that every later call scales from them, and not from the
        previous scale.

    .PARAMETER Scale
        The text size relative to the design size: 1 is 100 %, 0.8 is 80 %, 1.5 is 150 %.

    .EXAMPLE
        Set-FontScale -Scale 1.25
    #>
    param (
        [Parameter(Mandatory)]
        [ValidateRange(0.5, 3)]
        [double]$Scale
    )

    $resources = $psform.Resources
    if (-not $script:BaseFontSizes) {
        $script:BaseFontSizes = @{}
        foreach ($key in @($resources.Keys)) {
            if ($key -is [string] -and $key -match '^(FontSize|LineHeight)' -and $resources[$key] -is [double]) {
                $script:BaseFontSizes[$key] = $resources[$key]
            }
        }
    }

    # A MainWindow.xaml from before the text size tokens has none: its text keeps the design size
    if ($script:BaseFontSizes.Count -eq 0) { return }

    # Between BeginInit and EndInit the dictionary does not notify the window about each token,
    # so the window lays itself out once, at EndInit, instead of once per token
    $resources.BeginInit()
    try {
        foreach ($key in @($script:BaseFontSizes.Keys)) {
            $resources[$key] = [double][Math]::Round($script:BaseFontSizes[$key] * $Scale, 1)
        }
    }
    finally {
        $resources.EndInit()
    }
    $script:FontScale = $Scale
}
