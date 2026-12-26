function Get-OneDriveBlocker {
    <#
    .SYNOPSIS
        Returns why OneDrive must not be removed now, or nothing when it can be.

    .DESCRIPTION
        Changes nothing. Returns up to two objects with Kind and Items:
        - FolderBackup: the user folders (their names) that are inside a OneDrive folder. They would still point there
          after the removal.
        - CloudOnly: the first file that is only in the cloud. It would no longer open on this PC.
        - Unreadable, in place of CloudOnly: no such file was found, but a folder could not be listed, so nobody
          knows. That counts as a reason too.

    .PARAMETER Root
        The OneDrive folders. Empty and repeated ones are skipped.

    .PARAMETER UserFolder
        The user folders to check: name shown -> path.

    .PARAMETER Attribute
        The attribute that marks a cloud-only file, see Find-CloudOnlyItem. For tests.

    .EXAMPLE
        Get-OneDriveBlocker -Root $Env:OneDrive -UserFolder @{ Desktop = "$Env:USERPROFILE\Desktop" }
    #>
    param (
        [AllowEmptyCollection()][AllowEmptyString()][AllowNull()]
        [string[]]$Root,

        [System.Collections.IDictionary]$UserFolder = @{},

        [int]$Attribute = 0x400000
    )

    $roots = @($Root | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } |
        ForEach-Object { $_.TrimEnd('\') + '\' } | Sort-Object -Unique)

    $backedUp = @(foreach ($name in $UserFolder.Keys) {
        if (@($roots | Where-Object { Test-PathInside -Path $UserFolder[$name] -Parent $_ }).Count -gt 0) { $name }
    })
    if ($backedUp.Count -gt 0) { [PSCustomObject]@{ Kind = "FolderBackup"; Items = $backedUp } }

    $unreadable = $null
    foreach ($folder in $roots) {
        $search = Find-CloudOnlyItem -Path $folder -Attribute $Attribute
        if ($search.Found) { return [PSCustomObject]@{ Kind = "CloudOnly"; Items = @($search.Found) } }
        if (-not $unreadable) { $unreadable = $search.Unreadable }
    }
    if ($unreadable) { [PSCustomObject]@{ Kind = "Unreadable"; Items = @($unreadable.TrimEnd('\')) } }
}
