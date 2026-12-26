function ConvertFrom-WingetUpgradeTable {
    <#
    .SYNOPSIS
        Reads the packages from the text that `winget upgrade --include-unknown` prints.

    .DESCRIPTION
        winget prints one or more tables: a header line (Name, Id, Version, Available, Source, in the language of
        Windows), a line of dashes, then one line per package. A second table follows when some packages need
        explicit targeting. Text around the tables (the spinner, "15 upgrades available.") is skipped.

        A row is read from the right, because only the Name holds spaces and wide letters in a name shift the
        columns: the last word is the source (when the header has five columns), then the available version, the
        installed version ("< 1.2" and "> 1.2" stay one value) and the id. The name is the rest.
        A row whose id winget cut short (it ends with an ellipsis) is skipped with a warning, because it cannot be
        upgraded by id.

    .PARAMETER Lines
        The output of winget, one line per item.

    .EXAMPLE
        ConvertFrom-WingetUpgradeTable -Lines (winget upgrade --include-unknown)
    #>
    param(
        [AllowEmptyString()][AllowNull()][string[]]$Lines = @()
    )

    $ellipsis = [string][char]0x2026
    $clean = @($Lines | ForEach-Object { (("$_" -split "`r")[-1]).TrimEnd() })
    $result = New-Object System.Collections.Generic.List[object]

    $i = 0
    while ($i -lt $clean.Count) {
        # A table starts at a line of dashes under its header
        if ($i -eq 0 -or $clean[$i] -notmatch '^-{10,}$') { $i++; continue }

        $header = $clean[$i - 1]
        $columns = @([regex]::Matches($header, '\S+'))
        $i++
        if ($columns.Count -lt 4) { continue }
        $hasSource = $columns.Count -ge 5
        $lastStart = $columns[$columns.Count - 1].Index

        while ($i -lt $clean.Count) {
            $line = $clean[$i]
            # The table ends at a line that does not reach the last column ("15 upgrades available.", an empty line)
            if ($line.Length -le $lastStart -or $line -match '^-{10,}$') { break }
            $i++

            $words = New-Object System.Collections.Generic.List[string]
            foreach ($word in ($line -split '\s+')) { if ($word) { $words.Add($word) } }

            $source = ""
            if ($hasSource) { $source = $words[$words.Count - 1]; $words.RemoveAt($words.Count - 1) }
            if ($words.Count -lt 4) { continue }

            $available = $words[$words.Count - 1]; $words.RemoveAt($words.Count - 1)
            $version = $words[$words.Count - 1]; $words.RemoveAt($words.Count - 1)
            if ($words.Count -ge 3 -and ($words[$words.Count - 1] -eq '<' -or $words[$words.Count - 1] -eq '>')) {
                $version = "$($words[$words.Count - 1]) $version"; $words.RemoveAt($words.Count - 1)
            }
            $id = $words[$words.Count - 1]; $words.RemoveAt($words.Count - 1)
            $name = ($words -join ' ')

            if ($id.EndsWith($ellipsis)) {
                Write-Warning "winget cut the id of '$name' short ($id), so it cannot be upgraded from here. Upgrade it with winget upgrade in a wider console."
                continue
            }
            if (-not $name) { $name = $id }

            $result.Add([PSCustomObject]@{
                Name      = $name
                Id        = $id
                Version   = $version
                Available = $available
                Source    = $source
                Manager   = "winget"
            })
        }
    }

    return $result.ToArray()
}
