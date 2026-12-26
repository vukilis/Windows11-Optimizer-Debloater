function Test-PathInside {
    <#
    .SYNOPSIS
        Says whether a path is a folder, or lies inside it, from the two paths alone.

    .DESCRIPTION
        Compares whole folder names without regard to case, so C:\Users\x\OneDrive2 is not inside C:\Users\x\OneDrive.
        It reads nothing from the disk. An empty or relative path is never inside.

    .PARAMETER Path
        The path to check.

    .PARAMETER Parent
        The folder it may be inside of.

    .EXAMPLE
        Test-PathInside -Path "C:\Users\x\OneDrive\Desktop" -Parent "C:\Users\x\OneDrive"
    #>
    param (
        [string]$Path,
        [string]$Parent
    )

    foreach ($value in $Path, $Parent) {
        if ([string]::IsNullOrWhiteSpace($value) -or -not [System.IO.Path]::IsPathRooted($value)) { return $false }
    }

    # GetFullPath resolves ".." and forward slashes; one backslash at the end makes the compare stop at a whole name
    $fullPath = [System.IO.Path]::GetFullPath($Path).TrimEnd('\') + '\'
    $fullParent = [System.IO.Path]::GetFullPath($Parent).TrimEnd('\') + '\'
    return $fullPath.StartsWith($fullParent, [System.StringComparison]::OrdinalIgnoreCase)
}
