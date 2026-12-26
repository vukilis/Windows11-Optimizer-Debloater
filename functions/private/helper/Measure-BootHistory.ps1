function Measure-BootHistory {
    <#
    .SYNOPSIS
        Marks the boots that came after the first tweak and averages the boots before and after it.

    .DESCRIPTION
        Takes the boots Get-BootHistory read (Start, BootTime, MainPathBootTime, BootPostBootTime, in milliseconds)
        and returns the result the Boot time history card shows:
        - Boots: the same boots, newest first, each with AfterTweaks ($true when it started after FirstTweak);
        - FirstTweak: the time it compares with, or $null;
        - BeforeCount, AfterCount: how many boots on each side;
        - BeforeAverage, AfterAverage: the average time to desktop (MainPathBootTime) in milliseconds, or $null.
        Reads nothing itself, so a Pester test covers it.

    .PARAMETER Boots
        The boots, in any order.

    .PARAMETER FirstTweak
        When this app first changed a tweak (Get-FirstTweakTime), or $null.

    .EXAMPLE
        Measure-BootHistory -Boots $boots -FirstTweak (Get-FirstTweakTime)
    #>
    param(
        [object[]]$Boots = @(),
        $FirstTweak = $null
    )

    $marked = @(foreach ($boot in @($Boots | Where-Object { $_ } | Sort-Object Start -Descending)) {
        $after = $false
        if ($null -ne $FirstTweak) { $after = ([datetime]$boot.Start -gt [datetime]$FirstTweak) }
        [PSCustomObject]@{
            Start            = [datetime]$boot.Start
            BootTime         = [int]$boot.BootTime
            MainPathBootTime = [int]$boot.MainPathBootTime
            BootPostBootTime = [int]$boot.BootPostBootTime
            AfterTweaks      = $after
        }
    })

    $before = @($marked | Where-Object { -not $_.AfterTweaks })
    $afterBoots = @($marked | Where-Object { $_.AfterTweaks })
    $beforeAverage = $null
    $afterAverage = $null
    if ($null -ne $FirstTweak -and $before.Count -gt 0) { $beforeAverage = ($before | Measure-Object -Property MainPathBootTime -Average).Average }
    if ($afterBoots.Count -gt 0) { $afterAverage = ($afterBoots | Measure-Object -Property MainPathBootTime -Average).Average }

    [PSCustomObject]@{
        Boots         = $marked
        FirstTweak    = $FirstTweak
        BeforeCount   = $(if ($null -ne $FirstTweak) { $before.Count } else { 0 })
        AfterCount    = $afterBoots.Count
        BeforeAverage = $beforeAverage
        AfterAverage  = $afterAverage
    }
}
