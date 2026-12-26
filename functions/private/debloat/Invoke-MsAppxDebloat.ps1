function Invoke-MsAppxDebloat {
    <#
    .SYNOPSIS
        Returns the entries of msAppxDebloat.json ($appx) as objects: Id, Name (the AppX package name) and Content
        (the name the DEBLOAT tab shows; the package name when the entry has none) and Essential (true when the
        Recommended preset keeps the app).
    #>
    $result = @()
    foreach ($app in $appx) {
        $app = $app | ConvertFrom-Json
        $content = $app.name
        if ($app.PSObject.Properties.Name -contains 'content' -and $app.content) { $content = $app.content }

        $result += [PSCustomObject]@{
            Id        = $app.id
            Name      = $app.name
            Content   = $content
            Essential = ($app.PSObject.Properties.Name -contains 'essential' -and $app.essential -eq $true)
        }
    }

    return $result
}
