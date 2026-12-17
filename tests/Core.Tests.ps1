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

    It "validates every -Preset name in the script header maps to a preset list in preset.json" {
        $compile = Get-Content "compile.ps1" -Raw
        # The header checks -Preset by hand: a [ValidateSet()] on it breaks iwr | iex
        $compile | Should -Match '\[string\]\$Preset' -Because "the header needs a -Preset parameter"
        $compile | Should -Not -Match '\[ValidateSet\([^)]*\)\]\s*\r?\n\s*\[string\]\$Preset' -Because "a ValidateSet on -Preset breaks iwr | iex"
        $compile | Should -Match 'if \(\$Preset -and @\(([^)]*)\) -notcontains \$Preset\)' -Because "the header must check the -Preset name"
        $null = $compile -match 'if \(\$Preset -and @\(([^)]*)\) -notcontains \$Preset\)'
        $names = @([regex]::Matches($Matches[1], '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })
        $names.Count | Should -BeGreaterThan 0
        $presets = Get-Content "config\preset.json" -Raw | ConvertFrom-Json
        foreach ($name in $names) {
            $key = $name.ToLower() + "PresetButton"
            $presets.PSObject.Properties.Name | Should -Contain $key -Because "-Preset $name reads $key"
            @($presets.$key).Count | Should -BeGreaterThan 0 -Because "-Preset $name needs tweaks in $key"
        }
    }

    It "validates Invoke-ApplyPreset applies each preset's tweaks in preset.json order" {
        . ".\functions\public\config\Invoke-ApplyPreset.ps1"
        function Invoke-ApplyConfig { param($Config, $Source) [PSCustomObject]@{ Config = $Config; Source = $Source } }
        $presets = Get-Content "config\preset.json" -Raw | ConvertFrom-Json
        $sync = @{ configs = @{ preset = $presets } }
        foreach ($name in @("Fast", "Mega", "Ultra")) {
            $result = Invoke-ApplyPreset -Preset $name
            $result.Source | Should -Be "Preset $name"
            $expected = @($presets.($name.ToLower() + "PresetButton"))
            @($result.Config.tweaks.PSObject.Properties.Name) | Should -Be $expected
            foreach ($key in $expected) { $result.Config.tweaks.$key | Should -BeTrue }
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

Describe "Tweak preview" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\optimization\Get-TweakPreview.ps1"
    }

    It "lists registry, service, task, firewall and script changes, and the restart hint" {
        $tweaks = @'
{
  "TestOne": {
    "Type": "CheckBox", "Content": "Test one", "RequiresRestart": true,
    "registry": { "Path": "HKCU:\\Software\\Test", "Name": "Value1", "Type": "DWord", "Value": "0", "OriginalValue": "1" },
    "service": [ { "Name": "TestSvc", "StartupType": "Disabled", "OriginalType": "Automatic" } ],
    "ScheduledTask": [ { "Name": "\\Test\\Task", "State": "Disabled", "OriginalState": "Enabled" } ],
    "firewall": [ { "Group": "Test Group", "Profile": "Private", "Action": "Disable" } ],
    "InvokeScript": [ "\n  # First line\n  Do-Something\n  Do-More\n" ]
  },
  "TestTwo": {
    "Type": "CheckBox", "Content": "Test two",
    "registry": [
      { "Path": "HKLM:\\Software\\Test", "Name": "A", "Type": "String", "Value": "<RemoveEntry>", "OriginalValue": "x" },
      { "Path": "HKLM:\\Software\\Test", "Name": "B", "Type": "DWord", "Value": "1", "OriginalValue": "0" }
    ]
  }
}
'@ | ConvertFrom-Json

        $preview = @(Get-TweakPreview -TweakNames "TestOne", "Missing", "TestTwo" -Tweaks $tweaks)
        $preview.Count | Should -Be 2

        $preview[0].Content | Should -Be "Test one"
        $preview[0].RequiresRestart | Should -BeTrue
        @($preview[0].Changes.Kind) | Should -Be @("ScheduledTask", "Registry", "Script", "Service", "Firewall")
        ($preview[0].Changes | Where-Object Kind -eq "Registry").Text | Should -Be "HKCU:\Software\Test\Value1 = 0 (DWord)"
        ($preview[0].Changes | Where-Object Kind -eq "Script").Text | Should -Be "# First line (+2 more lines)"
        ($preview[0].Changes | Where-Object Kind -eq "Service").Text | Should -Be "TestSvc -> Disabled"

        $preview[1].RequiresRestart | Should -BeFalse
        @($preview[1].Changes).Count | Should -Be 2
        $preview[1].Changes[0].Text | Should -Be "Delete HKLM:\Software\Test\A"
    }

    It "previews every CheckBox tweak in tweaks.json without errors" {
        $tweaks = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        $names = @($tweaks.PSObject.Properties | Where-Object { $_.Value.Type -eq "CheckBox" } | ForEach-Object { $_.Name })
        $preview = @(Get-TweakPreview -TweakNames $names -Tweaks $tweaks -ErrorAction Stop)
        $preview.Count | Should -Be $names.Count
        foreach ($item in $preview) {
            $item.Content | Should -Not -BeNullOrEmpty -Because "$($item.Name) needs a label"
            @($item.Changes).Count | Should -BeGreaterThan 0 -Because "$($item.Name) should list what it changes"
        }
    }
}
