function Update-DiskCleanupView {
    <#
    .SYNOPSIS
        Shows measured sizes on the Disk cleanup card. UI thread only.

    .DESCRIPTION
        Sets the size label (CleanSize<Id>) of each measured item, keeps the sizes in $script:DiskCleanupSizes, and
        shows the total of all measured items in CleanupTotal (Run Disk Cleanup has no size and is not part of it), with an optional note after it (e.g. "Freed 1.2 GB").

    .PARAMETER Items
        The objects Measure-DiskCleanup returns (Id, Bytes, Text).

    .PARAMETER Note
        Text to add after the total.

    .EXAMPLE
        Update-DiskCleanupView -Items $Task.Result.Items -Note "Freed 1.2 GB"
    #>
    param (
        [Parameter(Mandatory)]
        [object[]]$Items,

        [string]$Note
    )

    foreach ($item in $Items) {
        $label = $psform.FindName("CleanSize$($item.Id)")
        if ($label) { $label.Text = $item.Text }
        $script:DiskCleanupSizes[$item.Id] = $item.Bytes
    }

    [int64]$total = 0
    foreach ($bytes in $script:DiskCleanupSizes.Values) {
        if ($null -ne $bytes) { $total += $bytes }
    }

    $text = "Total: " + (Format-ByteSize $total)
    if ($Note) { $text += ". $Note" }
    if ($wpf_CleanupTotal) { $wpf_CleanupTotal.Text = $text }
}
