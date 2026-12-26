function Find-CloudOnlyItem {
    <#
    .SYNOPSIS
        Looks for a file that is only in the cloud in a folder, without downloading anything.

    .DESCRIPTION
        Windows marks a file or folder whose content is not on this PC with the attribute RecallOnDataAccess
        (0x400000). The function reads only the attributes that the folder listing returns, opens no file, and stops
        at the first match. It returns one object:
        - Found: the path of the first cloud-only item, or $null.
        - Unreadable: the first folder that could not be listed, or $null. The caller decides what that means.

        Junctions and symbolic links are not followed. A OneDrive folder can be a reparse point too, so the
        ReparsePoint attribute alone does not skip a folder. A folder that disappears during the search is ignored.
        Checks Cancel (Assert-TaskNotCancelled) once per folder.

        Windows can hide these attributes from a program (its placeholder compatibility mode). It shows them to
        powershell.exe, and PowerShell 7 turns them on itself when it starts.

    .PARAMETER Path
        The folder to search. A folder that does not exist has no cloud-only items.

    .PARAMETER Attribute
        The attribute to look for, as a number, because .NET Framework has no name for it. A test passes another one:
        only the cloud sync driver can set the real one.

    .EXAMPLE
        (Find-CloudOnlyItem -Path $Env:OneDrive).Found
    #>
    param (
        [Parameter(Mandatory)]
        [string]$Path,

        [int]$Attribute = 0x400000
    )

    $result = [PSCustomObject]@{ Found = $null; Unreadable = $null }
    if (-not [System.IO.Directory]::Exists($Path)) { return $result }

    $root = New-Object System.IO.DirectoryInfo $Path
    if ([int]$root.Attributes -band $Attribute) {
        $result.Found = $root.FullName
        return $result
    }

    $pending = New-Object System.Collections.Generic.Stack[System.IO.DirectoryInfo]
    $pending.Push($root)

    while ($pending.Count -gt 0) {
        Assert-TaskNotCancelled
        $dir = $pending.Pop()

        try {
            foreach ($item in $dir.EnumerateFileSystemInfos()) {
                $attributes = [int]$item.Attributes
                if ($attributes -band $Attribute) {
                    $result.Found = $item.FullName
                    return $result
                }
                if ($item -isnot [System.IO.DirectoryInfo]) { continue }

                $isReparsePoint = $attributes -band [int][System.IO.FileAttributes]::ReparsePoint
                if ($isReparsePoint -and @('Junction', 'SymbolicLink') -contains "$($item.LinkType)") { continue }
                $pending.Push($item)
            }
        } catch {
            if ($_.Exception.GetBaseException() -is [System.IO.DirectoryNotFoundException]) { continue }
            Write-Verbose "Could not list $($dir.FullName): $($_.Exception.Message)"
            if (-not $result.Unreadable) { $result.Unreadable = $dir.FullName }
        }
    }

    return $result
}
