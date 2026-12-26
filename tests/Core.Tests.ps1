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
        foreach ($name in @("Fast", "Mega", "Ultra", "Laptop")) {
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

    It "validates every msAppxDebloat.json entry has a usable id, a unique name and a name to show" {
        $json = Get-Content "config\msAppxDebloat.json" -Raw | ConvertFrom-Json
        foreach ($app in $json) {
            # The id becomes the checkbox Name: WPF accepts only letters, digits and _, not starting with a digit
            $app.id | Should -Match '^[A-Za-z_][A-Za-z0-9_]*$' -Because "the id of $($app.name) is used as a WPF control name"
            $app.PSObject.Properties.Name | Should -Contain 'content' -Because "$($app.name) needs the name the DEBLOAT tab shows"
            $app.content | Should -Not -BeNullOrEmpty
        }
        @($json.id | Group-Object | Where-Object Count -gt 1).Count | Should -Be 0 -Because "each id is a control name"
        @($json.name | Group-Object | Where-Object Count -gt 1).Count | Should -Be 0 -Because "each package is listed once"
        $sorted = @($json.name | Sort-Object { $_.ToLowerInvariant() })
        ($json.name -join ',') | Should -Be ($sorted -join ',') -Because "the list is kept sorted by package name"
    }

    It "validates the Recommended preset keeps the everyday apps and removes the rest" {
        $json = Get-Content "config\msAppxDebloat.json" -Raw | ConvertFrom-Json
        foreach ($app in @($json | Where-Object { $_.PSObject.Properties.Name -contains 'essential' })) {
            $app.essential | Should -BeOfType [bool] -Because "essential on $($app.name) is true or false"
        }
        $kept = @($json | Where-Object { $_.PSObject.Properties.Name -contains 'essential' -and $_.essential } | ForEach-Object name)
        foreach ($name in "Microsoft.WindowsCalculator", "Microsoft.Windows.Photos", "Microsoft.WindowsNotepad", "Microsoft.ScreenSketch", "Microsoft.Paint") {
            $kept | Should -Contain $name -Because "the Recommended preset must not remove $name"
        }
        $kept.Count | Should -BeLessThan $json.Count -Because "the preset still removes something"
    }

    It "validates every storeId in msAppxDebloat.json is a Store id and is unique" {

        $json = Get-Content "config\msAppxDebloat.json" -Raw | ConvertFrom-Json
        $ids = @($json | Where-Object { $_.PSObject.Properties.Name -contains 'storeId' } | ForEach-Object { $_.storeId })
        $ids.Count | Should -BeGreaterThan 0
        foreach ($id in $ids) { $id | Should -Match '^[0-9A-Z]{12}$' -Because "Restore apps installs it with winget --source msstore" }
        $duplicates = @($ids | Group-Object | Where-Object Count -gt 1 | ForEach-Object Name)
        $duplicates | Should -BeNullOrEmpty -Because "each app has its own Store id"
    }
}

Describe "Boot time history" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\helper\Measure-BootHistory.ps1"
        $boots = @(
            [PSCustomObject]@{ Start = [datetime]"2026-12-01 08:00"; BootTime = 60000; MainPathBootTime = 40000; BootPostBootTime = 20000 },
            [PSCustomObject]@{ Start = [datetime]"2026-12-10 08:00"; BootTime = 30000; MainPathBootTime = 20000; BootPostBootTime = 10000 },
            [PSCustomObject]@{ Start = [datetime]"2026-12-03 08:00"; BootTime = 50000; MainPathBootTime = 30000; BootPostBootTime = 20000 }
        )
    }

    It "marks the boots after the first tweak and averages each side" {
        $result = Measure-BootHistory -Boots $boots -FirstTweak ([datetime]"2026-12-05 12:00")
        @($result.Boots).Count | Should -Be 3
        $result.Boots[0].Start | Should -Be ([datetime]"2026-12-10 08:00") -Because "the newest boot comes first"
        $result.Boots[0].AfterTweaks | Should -BeTrue
        $result.Boots[1].AfterTweaks | Should -BeFalse
        $result.BeforeCount | Should -Be 2
        $result.AfterCount | Should -Be 1
        $result.BeforeAverage | Should -Be 35000
        $result.AfterAverage | Should -Be 20000
    }

    It "compares nothing when no tweak was applied" {
        $result = Measure-BootHistory -Boots $boots -FirstTweak $null
        @($result.Boots | Where-Object AfterTweaks).Count | Should -Be 0
        $result.BeforeAverage | Should -BeNullOrEmpty
        $result.AfterAverage | Should -BeNullOrEmpty
    }
}

Describe "Copy system info" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\helper\Format-SystemInfo.ps1"
        $info = [PSCustomObject]@{
            Edition = "Microsoft Windows 11 Pro"; Architecture = "64-bit"; DisplayVersion = "25H2"; Build = "26200.7462"
            Cpu = @("AMD Ryzen 7 7800X3D 8-Core Processor")
            Gpus = @([PSCustomObject]@{ Name = "NVIDIA GeForce RTX 4070"; DriverVersion = "32.0.15.6094" })
            RamBytes = 31.9GB; RamSpeed = 6000
            Disks = @([PSCustomObject]@{ Name = "Samsung SSD 990 PRO 1TB"; Size = 1TB; PartitionStyle = "GPT"; Health = "Healthy"
                Drives = @([PSCustomObject]@{ Letter = "C"; Size = 900GB; Free = 450GB }) })
            Language = "en-US"; PowerShell = "7.5.1 (Core)"; Tool = "Release 2026.12.26"
        }
    }

    It "lists each fact on its own line" {
        $text = Format-SystemInfo -Info $info
        $text | Should -Match 'Windows:\s+Microsoft Windows 11 Pro 64-bit'
        $text | Should -Match 'Version:\s+25H2 \(build 26200\.7462\)'
        $text | Should -Match 'GPU:\s+NVIDIA GeForce RTX 4070 \(driver 32\.0\.15\.6094\)'
        $text | Should -Match 'RAM:\s+32 GB, 6000 MT/s'
        $text | Should -Match 'Disk:\s+Samsung SSD 990 PRO 1TB, 1\.0 TB, GPT, Healthy; C: 450\.0 GB free of 900\.0 GB'
        $text | Should -Match 'Tool:\s+Release 2026\.12\.26'
    }

    It "says Unknown or None for what was not read" {
        $empty = [PSCustomObject]@{ Edition = ""; Architecture = ""; DisplayVersion = ""; Build = ""; Cpu = @(); Gpus = @(); RamBytes = 0; RamSpeed = 0; Disks = @(); Language = ""; PowerShell = ""; Tool = "" }
        $text = Format-SystemInfo -Info $empty
        $text | Should -Match 'CPU:\s+Unknown'
        $text | Should -Match 'GPU:\s+None'
        $text | Should -Match 'RAM:\s+Unknown'
        $text | Should -Match 'Disk:\s+None'
    }

    It "reads nothing personal" {
        $source = Get-Content "$PSScriptRoot\..\functions\private\helper\Get-SystemInfo.ps1" -Raw
        foreach ($name in @('UserName', 'DNSHostName', 'COMPUTERNAME', 'SerialNumber', 'MACAddress', 'IPAddress', 'UniqueId')) {
            $source | Should -Not -Match $name -Because "Copy system info leaves out personal details"
        }
    }
}

Describe "winget upgrade table" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\installs\ConvertFrom-WingetUpgradeTable.ps1"
    }

    It "reads the packages of every table and skips the text around them" {
        $ellipsis = [string][char]0x2026
        $lines = @(
            "   - `r   \ `rName                          Id                       Version        Available     Source",
            "--------------------------------------------------------------------------------------------------",
            "Git                           Git.Git                  2.55.0.3       2.56.1.2      winget",
            "Microsoft Visual C++ v14 (x64) Microsoft.VCRedist.2015+.x64 14.51.36247.0 14.52.37029.0 winget",
            "Old Tool                      Vendor.OldTool           < 2.0          2.1           winget",
            "Cut Short                     Vendor.VeryLongId$ellipsis   1.0            1.1           winget",
            "4 upgrades available.",
            "",
            "The following packages have an upgrade available, but require explicit targeting for upgrade:",
            "Name                          Id                       Version        Available     Source",
            "--------------------------------------------------------------------------------------------------",
            "Pinned App                    Vendor.Pinned            1.0            2.0           msstore"
        )
        $packages = @(ConvertFrom-WingetUpgradeTable -Lines $lines 3>$null)
        $packages.Count | Should -Be 4
        $packages[0].Name | Should -Be "Git"
        $packages[0].Id | Should -Be "Git.Git"
        $packages[0].Version | Should -Be "2.55.0.3"
        $packages[0].Available | Should -Be "2.56.1.2"
        $packages[0].Source | Should -Be "winget"
        $packages[1].Name | Should -Be "Microsoft Visual C++ v14 (x64)"
        $packages[1].Id | Should -Be "Microsoft.VCRedist.2015+.x64"
        $packages[2].Version | Should -Be "< 2.0"
        $packages[3].Id | Should -Be "Vendor.Pinned"
        $packages[3].Source | Should -Be "msstore"
    }

    It "returns nothing when winget lists no table" {
        @(ConvertFrom-WingetUpgradeTable -Lines @("No installed package found matching input criteria.")).Count | Should -Be 0
    }
}

Describe "DNS benchmark" {
    BeforeAll {
        foreach ($name in "Get-DnsProviders", "Get-DnsResponseTime", "Measure-DnsServer") {
            . "$PSScriptRoot\..\functions\private\optimization\$name.ps1"
        }
    }

    It "has the same providers as the DNS dropdown, in the same order" {
        [xml]$xaml = Get-Content "$PSScriptRoot\..\xaml\MainWindow.xaml" -Raw
        $combo = $xaml.SelectSingleNode("//*[@Name='ddlDNS']")
        $items = @($combo.ChildNodes | Where-Object { $_.LocalName -eq "ComboBoxItem" } | ForEach-Object { $_.GetAttribute("Content") })
        $items.Count | Should -BeGreaterThan 0
        @((Get-DnsProviders).Keys) | Should -Be $items
    }

    It "returns the median without the first round" {
        $script:dnsCalls = 0
        Mock Get-DnsResponseTime { $script:dnsCalls++; if ($script:dnsCalls -le 2) { 500 } else { $script:dnsCalls * 10 } }
        # Counted: 30, 40, 50, 60
        Measure-DnsServer -Server "192.0.2.1" -Domains "a.test", "b.test" -Rounds 2 | Should -Be 45
    }

    It "gives up after two queries when the server never answers" {
        Mock Get-DnsResponseTime { $null }
        Measure-DnsServer -Server "192.0.2.1" | Should -BeNullOrEmpty
        Should -Invoke Get-DnsResponseTime -Times 2 -Exactly
    }

    It "counts a server that answers fewer than half of the queries as a timeout" {
        $script:dnsCalls = 0
        Mock Get-DnsResponseTime { $script:dnsCalls++; if ($script:dnsCalls % 4 -eq 1) { 10 } else { $null } }
        Measure-DnsServer -Server "192.0.2.1" | Should -BeNullOrEmpty
    }

    It "returns nothing, and no error, when nothing answers within the timeout" {
        $silent = New-Object System.Net.Sockets.UdpClient(0, [System.Net.Sockets.AddressFamily]::InterNetwork)
        try {
            $port = $silent.Client.LocalEndPoint.Port
            Get-DnsResponseTime -Server "127.0.0.1" -Domain "a.test" -Port $port -TimeoutMs 200 -ErrorAction Stop | Should -BeNullOrEmpty
        } finally { $silent.Close() }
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
