function Clear-DiskCleanupFolder {
    <#
    .SYNOPSIS
        Deletes a file, or everything inside a folder (the folder itself stays). Returns how many items could not be deleted.

    .DESCRIPTION
        Files that are in use (a temp file an app has open, a thumbnail cache Explorer holds) cannot be deleted; they
        are skipped and counted, and the console says how many. Checks Cancel between items.
        Meant to run in a background task.

    .PARAMETER Path
        A file or a folder.

    .PARAMETER Filter
        With a folder: delete only the files directly in it that match, e.g. "thumbcache_*.db".

    .EXAMPLE
        Clear-DiskCleanupFolder -Path "$env:SystemRoot\Temp"
    #>
    param (
        [Parameter(Mandatory)]
        [string]$Path,

        [string]$Filter
    )

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        try {
            Remove-Item -LiteralPath $Path -Force -ErrorAction Stop
            return 0
        } catch {
            Write-Warning "Cannot delete ${Path}: $($_.Exception.Message)"
            return 1
        }
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return 0 }

    $items = if ($Filter) {
        @(Get-ChildItem -LiteralPath $Path -Filter $Filter -Force -File -ErrorAction SilentlyContinue)
    } else {
        @(Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue)
    }

    $failed = 0
    foreach ($item in $items) {
        Assert-TaskNotCancelled
        try {
            # A link (junction) is deleted itself; its target is left alone
            if ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint) {
                $item.Delete()
            } else {
                Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop
            }
        } catch {
            $failed++
        }
    }

    if ($failed -gt 0) { Write-Host "${Path}: $failed item(s) are in use and were skipped." -ForegroundColor DarkGray }
    return $failed
}
