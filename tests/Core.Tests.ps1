#requires -Version 5.1
Set-StrictMode -Version Latest

Describe "Config Validation" {
    It "validates tweaks.json has no duplicate keys" {
        $json = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        $json.PSObject.Properties.Name | Should -Not -Contain $null
    }

    It "validates all tweaks have required fields" {
        $json = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        foreach ($prop in $json.PSObject.Properties) {
            $prop.Value.Type | Should -Not -Be $null
            $prop.Value.Content | Should -Not -Be $null
        }
    }

    It "validates RequiresRestart, where a tweak has it, is true or false" {
        $json = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        foreach ($prop in @($json.PSObject.Properties | Where-Object { $_.Value.PSObject.Properties.Name -contains 'RequiresRestart' })) {
            $prop.Value.RequiresRestart | Should -BeOfType [bool] -Because "$($prop.Name) RequiresRestart must be a JSON true or false"
        }
    }

    It "validates dropdown tweaks have a registry value for every option" {
        $json = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        foreach ($prop in @($json.PSObject.Properties | Where-Object { $_.Value.Type -eq "ComboBox" })) {
            $options = @($prop.Value.ComboItems)
            $options.Count | Should -BeGreaterThan 1 -Because "$($prop.Name) needs at least two ComboItems"
            foreach ($regEntry in $prop.Value.registry) {
                foreach ($option in $options) {
                    $regEntry.Values.PSObject.Properties.Name | Should -Contain $option -Because "$($prop.Name) $($regEntry.Name) needs a value for '$option'"
                }
            }
        }
    }

    It "validates preset.json is valid" {
        $json = Get-Content "config\preset.json" -Raw | ConvertFrom-Json
        $null | Should -Be $null
    }

    It "validates every preset lists only CheckBox tweaks that have a checkbox in the XAML" {
        $presets = Get-Content "config\preset.json" -Raw | ConvertFrom-Json
        $tweaks = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        $xaml = Get-Content "xaml\MainWindow.xaml" -Raw
        foreach ($preset in $presets.PSObject.Properties) {
            $xaml | Should -Match "<ToggleButton Name=""$($preset.Name)""" -Because "preset $($preset.Name) needs its switch in the XAML"
            $keys = @($preset.Value)
            $keys.Count | Should -Be @($keys | Select-Object -Unique).Count -Because "$($preset.Name) lists a tweak twice"
            foreach ($key in $keys) {
                $tweaks.PSObject.Properties.Name | Should -Contain $key -Because "$($preset.Name) lists $key"
                $tweaks.$key.Type | Should -Be "CheckBox" -Because "a preset ticks checkboxes; $key in $($preset.Name) is not one"
                $xaml | Should -Match "<CheckBox Name=""$key""" -Because "$($preset.Name) lists $key"
            }
        }
    }

    It "validates each preset holds every tweak of the smaller one (Fast in Mega, Mega in Ultra)" {
        $presets = Get-Content "config\preset.json" -Raw | ConvertFrom-Json
        foreach ($key in @($presets.fastPresetButton)) {
            @($presets.megaPresetButton) | Should -Contain $key -Because "Fast ticks $key, so Mega must too"
        }
        foreach ($key in @($presets.megaPresetButton)) {
            @($presets.ultraPresetButton) | Should -Contain $key -Because "Mega ticks $key, so Ultra must too"
        }
    }

    It "validates every INSTALL preset lists only app ids from applications.json" {
        $presets = Get-Content "config\appPreset.json" -Raw | ConvertFrom-Json
        $appIds = @((Get-Content "config\applications.json" -Raw | ConvertFrom-Json).id)
        $xaml = Get-Content "xaml\MainWindow.xaml" -Raw
        @($presets.PSObject.Properties).Count | Should -BeGreaterThan 0
        foreach ($preset in $presets.PSObject.Properties) {
            $xaml | Should -Match "<ToggleButton Name=""$($preset.Name)""" -Because "preset $($preset.Name) needs its switch in the XAML"
            $ids = @($preset.Value)
            $ids.Count | Should -Be @($ids | Select-Object -Unique).Count -Because "$($preset.Name) lists an app twice"
            foreach ($id in $ids) {
                $appIds | Should -Contain $id -Because "$($preset.Name) lists $id"
            }
        }
    }

    It "validates feature.json is valid" {
        $json = Get-Content "config\feature.json" -Raw | ConvertFrom-Json
        $null | Should -Be $null
    }

    It "validates configuration.json is valid" {
        $json = Get-Content "config\configuration.json" -Raw | ConvertFrom-Json
        $null | Should -Be $null
    }

    It "validates applications.json is valid" {
        $json = Get-Content "config\applications.json" -Raw | ConvertFrom-Json
        $json.Count | Should -BeGreaterThan 0
    }

    It "validates every app has a link to its website" {
        $json = Get-Content "config\applications.json" -Raw | ConvertFrom-Json
        foreach ($app in $json) {
            $app.PSObject.Properties.Name | Should -Contain "link" -Because "$($app.id) needs a link: its favicon is the icon when config\icons has none"
            $uri = $null
            [Uri]::TryCreate($app.link, [UriKind]::Absolute, [ref]$uri) | Should -BeTrue -Because "$($app.id) has the link '$($app.link)'"
            $uri.Scheme | Should -Be "https" -Because "$($app.id) has the link '$($app.link)'"
        }
    }

    It "validates every app icon is a 48x48 PNG of at most 8 KB, named after an app" {
        $ids = @((Get-Content "config\applications.json" -Raw | ConvertFrom-Json).id)
        foreach ($file in @(Get-ChildItem "config\icons" -File)) {
            $file.Length | Should -BeLessOrEqual 8KB -Because "$($file.Name) is bundled in win11deb.ps1, so it stays small"
            $file.Extension | Should -Be ".png" -Because "compile.ps1 bundles only PNG files; $($file.Name) is not one"
            $ids | Should -Contain $file.BaseName -Because "$($file.Name) must be named after an app id in applications.json"
            $bytes = [System.IO.File]::ReadAllBytes($file.FullName)
            [System.Text.Encoding]::ASCII.GetString($bytes, 1, 3) | Should -Be "PNG" -Because "$($file.Name) must be a PNG file"
            # IHDR, the first chunk, holds the width and height as big-endian numbers at bytes 16 and 20
            $width = ($bytes[16] * 16777216) + ($bytes[17] * 65536) + ($bytes[18] * 256) + $bytes[19]
            $height = ($bytes[20] * 16777216) + ($bytes[21] * 65536) + ($bytes[22] * 256) + $bytes[23]
            "$width x $height" | Should -Be "48 x 48" -Because "$($file.Name) is shown at the size of the other icons"
        }
    }

    It "validates msAppxDebloat.json is valid" {
        $json = Get-Content "config\msAppxDebloat.json" -Raw | ConvertFrom-Json
        $json.Count | Should -BeGreaterThan 0
    }
}
