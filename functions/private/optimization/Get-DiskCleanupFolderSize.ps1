function Get-DiskCleanupFolderSize {
    <#
    .SYNOPSIS
        Returns the size in bytes of a file, or of all the files under a folder.

    .DESCRIPTION
        Walks the folder with System.IO and skips links (reparse points), so a junction such as
        "Documents and Settings" in Windows.old is not counted twice or followed in a loop.
        Folders it cannot read are skipped. A path that does not exist is 0 bytes.
        Checks Cancel (Assert-TaskNotCancelled) once per folder, so a large folder does not hold up the task.

    .PARAMETER Path
        A file or a folder.

    .PARAMETER Filter
        With a folder: count only the files directly in it that match (no subfolders), e.g. "thumbcache_*.db".

    .EXAMPLE
        Get-DiskCleanupFolderSize -Path "$env:SystemRoot\SoftwareDistribution\Download"
    #>
    param (
        [Parameter(Mandatory)]
        [string]$Path,

        [string]$Filter
    )

    if (Test-Path -LiteralPath $Path -PathType Leaf) {
        return [int64](Get-Item -LiteralPath $Path -Force).Length
    }
    if (-not (Test-Path -LiteralPath $Path -PathType Container)) { return [int64]0 }

    [int64]$total = 0
    $skipped = 0
    $pending = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    $pending.Push((New-Object System.IO.DirectoryInfo $Path))

    while ($pending.Count -gt 0) {
        Assert-TaskNotCancelled
        $dir = $pending.Pop()

        try {
            $files = if ($Filter) { $dir.GetFiles($Filter) } else { $dir.GetFiles() }
            foreach ($file in $files) { $total += $file.Length }
        } catch {
            $skipped++
        }
        if ($Filter) { continue }

        try {
            foreach ($sub in $dir.GetDirectories()) {
                if (-not ($sub.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) { $pending.Push($sub) }
            }
        } catch {
            $skipped++
        }
    }

    if ($skipped -gt 0) { Write-Verbose "${Path}: $skipped folder(s) could not be read and were not counted." }
    return $total
}
