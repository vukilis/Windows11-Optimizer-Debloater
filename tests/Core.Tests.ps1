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
        function Set-RestorePoint { $true }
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

Describe "Install and debloat results" {
    BeforeAll {
        foreach ($name in "installs\Get-PackageExitResult", "installs\Invoke-ManageInstall", "installs\Invoke-ManagePackages",
                          "debloat\Remove-WinDebloatAPPX", "debloat\Invoke-RemoveAppxPackages", "debloat\Invoke-WindowsPowerShell",
                          "helper\Format-ResultSummary") {
            . "$PSScriptRoot\..\functions\private\$name.ps1"
        }
        function Assert-TaskNotCancelled { }
        function Write-TaskProgress { param($Message, $Step, $Total) }
        function Request-Restart { param($Reason) }
    }

    It "reads <manager> exit code <code> when <manage> as <outcome>" -TestCases @(
        @{ manager = "winget"; manage = "Installing";   code = 0;           outcome = "Done";      restart = $false }
        @{ manager = "winget"; manage = "Installing";   code = -1978335189; outcome = "Unchanged"; restart = $false }   # 0x8A15002B
        @{ manager = "winget"; manage = "Installing";   code = -1978335135; outcome = "Unchanged"; restart = $false }   # 0x8A150061
        @{ manager = "winget"; manage = "Installing";   code = -1978335212; outcome = "Failed";    restart = $false }   # 0x8A150014
        @{ manager = "winget"; manage = "Uninstalling"; code = -1978335212; outcome = "Unchanged"; restart = $false }
        @{ manager = "winget"; manage = "Installing";   code = -1978334967; outcome = "Done";      restart = $true }    # 0x8A150109
        @{ manager = "winget"; manage = "Installing";   code = 1;           outcome = "Failed";    restart = $false }
        @{ manager = "choco";  manage = "Installing";   code = 0;           outcome = "Done";      restart = $false }
        @{ manager = "choco";  manage = "Installing";   code = 3010;        outcome = "Done";      restart = $true }
        @{ manager = "choco";  manage = "Uninstalling"; code = 1605;        outcome = "Unchanged"; restart = $false }
        @{ manager = "choco";  manage = "Installing";   code = 1605;        outcome = "Failed";    restart = $false }
    ) {
        $result = Get-PackageExitResult -PackageManager $manager -Manage $manage -ExitCode $code
        $result.Outcome | Should -Be $outcome
        $result.RestartNeeded | Should -Be $restart
        if ($outcome -ne "Done") { $result.Reason | Should -Not -BeNullOrEmpty -Because "the user sees why" }
    }

    It "returns one result per package and goes on after a failure" {
        Mock Get-Command { $true }
        Mock Request-Restart { }
        Mock Start-Process {
            $exit = 0
            if ($ArgumentList -match "Bad\.App") { $exit = -1978335224 }     # 0x8A150008
            if ($ArgumentList -match "Restart\.App") { $exit = -1978334967 }
            [PSCustomObject]@{ ExitCode = $exit }
        }
        $packages = @(foreach ($name in "Bad", "Good", "Restart") { [PSCustomObject]@{ Name = $name; PackageManager = "winget"; PackageName = "$name.App" } })
        $results = @(Invoke-ManagePackages -Packages $packages -Manage "Installing" 3>$null 6>$null)
        @($results.Outcome) | Should -Be @("Failed", "Done", "Done")
        $results[0].Reason | Should -Match "download failed.*0x8A150008"
        $results[0].Item.PackageName | Should -Be "Bad.App" -Because "Retry failed runs it again"
        Should -Invoke Request-Restart -Times 1 -Exactly -ParameterFilter { $Reason -eq "Restart" }
    }

    It "fails when the package manager is missing" {
        Mock Get-Command { }
        Mock Start-Process { throw "must not start" }
        $result = Invoke-ManageInstall -PackageManger "winget" -manage "Installing" -program "Git" -PackageName "Git.Git" 3>$null
        $result.Outcome | Should -Be "Failed"
        $result.Reason | Should -Match "winget is not installed"
    }

    It "reports a removed app as <outcome> when Windows says <answer>" -TestCases @(
        @{ outcome = "Done";      answer = '{"Found":2,"UserLeft":0,"ProvisionedLeft":0,"ReadFailed":false,"Error":null}' }
        @{ outcome = "Unchanged"; answer = '{"Found":0,"UserLeft":0,"ProvisionedLeft":0,"ReadFailed":false,"Error":null}' }
        @{ outcome = "Failed";    answer = '{"Found":1,"UserLeft":1,"ProvisionedLeft":0,"ReadFailed":false,"Error":"Removal failed"}' }
        @{ outcome = "Failed";    answer = '{"Found":1,"UserLeft":0,"ProvisionedLeft":1,"ReadFailed":false,"Error":null}' }
        @{ outcome = "Failed";    answer = '{"Found":1,"UserLeft":0,"ProvisionedLeft":0,"ReadFailed":true,"Error":"Access denied"}' }
        @{ outcome = "Failed";    answer = '' }
    ) {
        $script:appxAnswer = $answer
        Mock Invoke-WindowsPowerShell { $script:appxAnswer }
        $results = @(Invoke-RemoveAppxPackages -Names "Some.App" 3>$null 6>$null)
        $results.Count | Should -Be 1
        $results[0].Outcome | Should -Be $outcome
        $results[0].Item | Should -Be "Some.App"
        if ($outcome -eq "Failed") { $results[0].Reason | Should -Not -BeNullOrEmpty }
    }

    It "sums up the results" {
        $newResults = { param($Done, $Unchanged, $Failed)
            @("Done") * $Done + @("Unchanged") * $Unchanged + @("Failed") * $Failed | ForEach-Object { [PSCustomObject]@{ Outcome = $_ } } }
        Format-ResultSummary -Results (& $newResults 8 0 2) -Action Installing | Should -Be "8 installed, 2 failed"
        Format-ResultSummary -Results (& $newResults 3 1 0) -Action Installing | Should -Be "3 installed, 1 already up to date"
        Format-ResultSummary -Results (& $newResults 0 0 2) -Action Removing | Should -Be "2 failed"
        Format-ResultSummary -Results @() -Action Uninstalling | Should -Be "0 uninstalled"
    }
}

Describe "Tweak state" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\optimization\Get-RegistryEntryValue.ps1"
        . "$PSScriptRoot\..\functions\private\optimization\Get-TweakState.ps1"
        . "$PSScriptRoot\..\functions\private\helper\Invoke-Scripts.ps1"

        $tweaks = @'
{
  "Registry": { "Type": "CheckBox", "Content": "Registry", "registry": [
    { "Path": "HKCU:\\Test", "Name": "A", "Type": "DWord", "Value": "0", "OriginalValue": "1" },
    { "Path": "HKCU:\\Test", "Name": "B", "Type": "DWord", "Value": "<RemoveEntry>", "OriginalValue": "1" },
    { "Path": "HKCU:\\Test", "Name": "Same", "Type": "DWord", "Value": "1", "OriginalValue": "1" } ] },
  "OnlySame": { "Type": "CheckBox", "Content": "Only same", "registry": { "Path": "HKCU:\\Test", "Name": "Same", "Type": "DWord", "Value": "1", "OriginalValue": "1" } },
  "Service": { "Type": "CheckBox", "Content": "Service", "service": [
    { "Name": "SvcA", "StartupType": "Disabled", "OriginalType": "Manual" },
    { "Name": "SvcMissing", "StartupType": "Disabled", "OriginalType": "Manual" } ] },
  "ServiceMissing": { "Type": "CheckBox", "Content": "Missing", "service": [ { "Name": "SvcMissing", "StartupType": "Disabled", "OriginalType": "Manual" } ] },
  "Task": { "Type": "CheckBox", "Content": "Task", "ScheduledTask": [
    { "Name": "Folder\\TaskA", "State": "Disabled", "OriginalState": "Enabled" },
    { "Name": "Folder\\TaskB", "State": "Enabled", "OriginalState": "Disabled" } ] },
  "ScriptYes": { "Type": "CheckBox", "Content": "Yes", "DetectScript": "$true", "InvokeScript": [ "x" ] },
  "ScriptNo": { "Type": "CheckBox", "Content": "No", "DetectScript": "1 -eq 2", "InvokeScript": [ "x" ] },
  "ScriptSilent": { "Type": "CheckBox", "Content": "Silent", "DetectScript": "if ($false) { $false }", "InvokeScript": [ "x" ] },
  "ScriptFails": { "Type": "CheckBox", "Content": "Fails", "DetectScript": "throw 'no'", "InvokeScript": [ "x" ] },
  "ScriptOnly": { "Type": "CheckBox", "Content": "Only", "InvokeScript": [ "x" ] }
}
'@ | ConvertFrom-Json
        $script:fakeRegistry = @{}
    }

    It "is <state> when A is <a> and B is <b>" -TestCases @(
        @{ state = "Applied";    a = 0;     b = $null; matched = 2 }
        @{ state = "Partial";    a = 0;     b = 1;     matched = 1 }
        @{ state = "Partial";    a = $null; b = $null; matched = 1 }
        @{ state = "NotApplied"; a = 1;     b = 1;     matched = 0 }
    ) {
        $script:fakeRegistry = @{ A = $a; B = $b; Same = 1 }
        Mock Get-RegistryEntryValue { $value = $script:fakeRegistry[$Name]; [PSCustomObject]@{ Exists = ($null -ne $value); Value = $value } }
        $result = Get-TweakState -TweakName "Registry" -Tweaks $tweaks
        $result.State | Should -Be $state
        $result.Matched | Should -Be $matched
        $result.Total | Should -Be 2 -Because "an entry with the same Value and OriginalValue says nothing"
    }

    It "is Unknown when every entry has the same Value and OriginalValue" {
        Mock Get-RegistryEntryValue { [PSCustomObject]@{ Exists = $true; Value = 1 } }
        (Get-TweakState -TweakName "OnlySame" -Tweaks $tweaks).State | Should -Be "Unknown"
    }

    It "leaves out the services this PC does not have" {
        Mock Get-Service { if ($Name -eq "SvcA") { [PSCustomObject]@{ StartType = "Disabled" } } }
        $result = Get-TweakState -TweakName "Service" -Tweaks $tweaks
        $result.State | Should -Be "Applied"
        $result.Total | Should -Be 1
        (Get-TweakState -TweakName "ServiceMissing" -Tweaks $tweaks).State | Should -Be "Unknown"
    }

    It "reads a Ready task as enabled" {
        Mock Get-ScheduledTask { [PSCustomObject]@{ State = "Ready" } }
        $result = Get-TweakState -TweakName "Task" -Tweaks $tweaks
        $result.State | Should -Be "Partial"
        $result.Matched | Should -Be 1
    }

    It "takes the answer of DetectScript, and Unknown when there is none" {
        (Get-TweakState -TweakName "ScriptYes" -Tweaks $tweaks).State | Should -Be "Applied"
        (Get-TweakState -TweakName "ScriptNo" -Tweaks $tweaks).State | Should -Be "NotApplied"
        (Get-TweakState -TweakName "ScriptSilent" -Tweaks $tweaks).State | Should -Be "Unknown"
        (Get-TweakState -TweakName "ScriptFails" -Tweaks $tweaks 3>$null).State | Should -Be "Unknown"
        (Get-TweakState -TweakName "ScriptOnly" -Tweaks $tweaks).State | Should -Be "Unknown"
    }

    It "reads real registry values, a large DWord as a positive number" {
        New-Item -Path "TestRegistry:\Values" -Force | Out-Null
        New-ItemProperty -Path "TestRegistry:\Values" -Name "Large" -PropertyType DWord -Value ([BitConverter]::ToInt32([byte[]](255, 255, 255, 255), 0)) | Out-Null
        "$((Get-RegistryEntryValue -Path "TestRegistry:\Values" -Name "Large").Value)" | Should -Be "4294967295"
        (Get-RegistryEntryValue -Path "TestRegistry:\Values" -Name "Missing").Exists | Should -BeFalse
        (Get-RegistryEntryValue -Path "TestRegistry:\NoKey" -Name "Missing").Exists | Should -BeFalse
    }

    It "validates every DetectScript in tweaks.json parses, and every script-only tweak has one unless it is a one-time action" {
        $json = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        foreach ($prop in $json.PSObject.Properties) {
            $fields = @($prop.Value.PSObject.Properties.Name)
            if ($fields -contains 'DetectScript') {
                $prop.Value.DetectScript | Should -BeOfType [string]
                $errors = $null
                $null = [System.Management.Automation.Language.Parser]::ParseInput($prop.Value.DetectScript, [ref]$null, [ref]$errors)
                @($errors).Count | Should -Be 0 -Because "the DetectScript of $($prop.Name) must parse"
            } elseif ($prop.Value.Type -eq "CheckBox" -and $fields -notcontains 'registry' -and $fields -notcontains 'service' -and $fields -notcontains 'ScheduledTask') {
                @("DblSystemRestore", "DblRestartPC") | Should -Contain $prop.Name -Because "Detect applied cannot check $($prop.Name) without a DetectScript"
            }
        }
    }
}

Describe "Restart Computer" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\optimization\Get-TweakRunOrder.ps1"
        $tweaks = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
    }

    It "is the last checkbox tweak in tweaks.json, so Run tweaks applies it last" {
        @($tweaks.PSObject.Properties | Where-Object { $_.Value.Type -eq "CheckBox" } | ForEach-Object Name)[-1] | Should -Be "DblRestartPC"
    }

    It "comes last whatever the order of the names, and the rest follows tweaks.json" {
        $order = @(Get-TweakRunOrder -Names "DblRestartPC", "DblServicesManual", "DblNoSuchTweak", "DblTelemetry" -Tweaks $tweaks 3>$null)
        $order | Should -Be @("DblTelemetry", "DblServicesManual", "DblRestartPC")
    }

    It "is never forced, so open apps can stop it" {
        $tweaks.DblRestartPC.InvokeScript | Should -Be "Invoke-RestartWindows"
        foreach ($file in @(Get-ChildItem "functions", "scripts" -Recurse -Filter *.ps1)) {
            Get-Content $file.FullName -Raw | Should -Not -Match 'Restart-Computer' -Because "$($file.Name) must use Invoke-RestartWindows"
        }
    }

    It "finds no exit in functions or tweak scripts, because it can close the user's console" {
        # DblWindowsAI hands its script block to a separate powershell.exe, where exit is right
        $sources = @{}
        foreach ($file in @(Get-ChildItem "functions" -Recurse -Filter *.ps1)) { $sources[$file.Name] = Get-Content $file.FullName -Raw }
        foreach ($prop in $tweaks.PSObject.Properties) {
            foreach ($field in "InvokeScript", "UndoScript", "DetectScript") {
                if ($prop.Value.PSObject.Properties.Name -contains $field) { $sources["$($prop.Name) $field"] = @($prop.Value.$field) -join "`n" }
            }
        }
        foreach ($name in $sources.Keys) {
            $source = $sources[$name] -replace '(?s)\$RecallCommand = \{.*?exit 1 \}\s*\}', ''
            $ast = [System.Management.Automation.Language.Parser]::ParseInput($source, [ref]$null, [ref]$null)
            $found = $ast.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)
            @($found).Count | Should -Be 0 -Because "$name must use return"
        }
    }
}

Describe "Config file" {
    BeforeAll {
        foreach ($name in "private\optimization\Get-TweakRunOrder", "private\optimization\Get-TweakToggleState", "private\optimization\Get-TweakComboSelection",
                          "private\optimization\Get-TweakSwitchStates", "private\optimization\Get-TweakSwitchChanges", "private\optimization\Invoke-TweakSwitchChanges",
                          "private\optimization\Get-RegistryEntryValue", "private\config\Invoke-FeatureEntry", "private\config\Get-UpdateMode",
                          "private\config\Get-UpdatePauseExpiry", "private\config\Test-UpdatePauseLeftover",
                          "private\config\Invoke-UpdateMode", "public\config\Invoke-ApplyConfig") {
            . "$PSScriptRoot\..\functions\$name.ps1"
        }
        # Stand-ins that only note what would run: these tests change nothing on the PC
        $script:log = New-Object System.Collections.Generic.List[string]
        function Assert-TaskNotCancelled { }
        function Write-TaskProgress { param($Message, $Step, $Total) }
        function Request-Restart { param($Reason, $TweakNames) }
        function Save-TweakSnapshot { param($TweakNames, $Action) $script:log.Add("snapshot $(@($TweakNames) -join ',')") }
        function Invoke-ApplyDNS { param($Provider) $script:log.Add("dns $Provider") }
        function Set-RegistryValue { param($Path, $Name, $Type, $Value) $script:log.Add("registry $Name") }
        function Set-ScheduledTaskState { param($Name, $State) }
        function Set-WinService { param($Name, $StartupType) $script:log.Add("service $Name") }
        function Invoke-Scripts { param($Name, $Script) $script:log.Add("script $Name") }
        function Set-TweakToggle { param($Name, $IsOn) $script:log.Add("toggle $Name $IsOn") }
        function Set-TweakDropdown { param($Name, $Option) $script:log.Add("dropdown $Name $Option") }
        function Enable-WindowsOptionalFeature {
            [CmdletBinding()] param([switch]$Online, $FeatureName, [switch]$All, [switch]$NoRestart)
            if ($FeatureName -eq "Missing") { throw "no such feature" }
            $script:log.Add("feature $FeatureName")
        }
        function Invoke-RemoveAppxPackages { param($Names) $script:log.Add("debloat"); [PSCustomObject]@{ Name = "x"; Outcome = "Done"; Reason = "" } }
        function Invoke-APPX { [PSCustomObject]@{ Id = "git"; Name = "Git"; Winget = "Git.Git"; Choco = "git" } }
        function Invoke-ManagePackages { param($Packages, $Manage) $script:log.Add("install $(@($Packages | ForEach-Object { $_.PackageName }) -join ',')"); [PSCustomObject]@{ Name = "Git"; Outcome = "Done"; Reason = "" } }
        function Write-ResultSummary { param($Results, $Action) }
        function Invoke-RestartWindows { $script:log.Add("restart") }
        foreach ($name in "Invoke-UpdatesDisable", "Invoke-PauseUpdate", "Invoke-UpdatesSecurity", "Invoke-UpdatesDefault", "Invoke-FixesUpdate") {
            Set-Item "function:$name" ([scriptblock]::Create("`$script:log.Add('$name')"))
        }

        $features = Get-Content "config\feature.json" -Raw | ConvertFrom-Json
        $testTweaks = @'
{
  "DblOne": { "Type": "CheckBox", "Content": "One", "registry": { "Path": "HKCU:\\Test", "Name": "One", "Type": "DWord", "Value": "1", "OriginalValue": "0" } },
  "ToggleA": { "Type": "Toggle", "Content": "A", "registry": [ { "Path": "HKCU:\\Win11debTestNoKey", "Name": "A", "Type": "DWord", "Value": "1", "OriginalValue": "0", "DefaultState": "true" } ] },
  "ToggleB": { "Type": "Toggle", "Content": "B", "registry": [ { "Path": "HKCU:\\Win11debTestNoKey", "Name": "B", "Type": "DWord", "Value": "1", "OriginalValue": "0", "DefaultState": "false" } ] },
  "ComboC": { "Type": "ComboBox", "Content": "C", "ComboItems": [ "Default", "Off" ], "registry": [ { "Path": "HKCU:\\Win11debTestNoKey", "Name": "C", "Type": "DWord", "Values": { "Default": "<RemoveEntry>", "Off": "1" } } ] },
  "DblTwo": { "Type": "CheckBox", "Content": "Two", "service": [ { "Name": "Two", "StartupType": "Manual", "OriginalType": "Automatic" } ] },
  "DblRestartPC": { "Type": "CheckBox", "Content": "Restart", "InvokeScript": [ "Invoke-RestartWindows" ] }
}
'@ | ConvertFrom-Json
        $sync = @{ configs = @{ tweaks = $testTweaks; feature = $features }; RestartReasons = @() }
    }

    BeforeEach { $script:log.Clear() }

    It "applies every part in order and restarts at the very end" {
        $config = '{ "updates": { "mode": "disable" }, "dns": { "provider": "Google" }, "features": { "FeatureSandbox": true, "FeatureWsl": false },
            "tweaks": { "DblRestartPC": true, "DblTwo": true, "DblOne": true }, "toggles": { "ToggleB": true, "ToggleA": true }, "dropdowns": { "ComboC": "Off" },
            "debloatedApps": [ "Some.App" ], "packageManager": "winget", "installApps": { "git": true } }' | ConvertFrom-Json
        Invoke-ApplyConfig -Config $config -Source "Test" 6>$null | Should -BeTrue
        $script:log | Should -Be @("snapshot DblOne,DblTwo,ToggleB,ToggleA,ComboC", "dns Google", "toggle ToggleB True", "dropdown ComboC Off", "registry One", "service Two",
            "feature Containers-DisposableClientVM", "debloat", "install Git.Git", "Invoke-UpdatesDisable", "restart")
    }

    It "applies the update modes that reset values before the tweaks" {
        $config = '{ "updates": { "mode": "security" }, "tweaks": { "DblOne": true } }' | ConvertFrom-Json
        Invoke-ApplyConfig -Config $config -Source "Test" 6>$null | Should -BeTrue
        $script:log | Should -Be @("snapshot DblOne", "Invoke-UpdatesSecurity", "registry One")
    }

    It "still applies a config file from before the switches and dropdowns" {
        $config = '{ "tweaks": { "DblOne": true }, "features": {}, "debloatedApps": [], "packageManager": "winget", "installApps": {} }' | ConvertFrom-Json
        Invoke-ApplyConfig -Config $config -Source "Test" 6>$null | Should -BeTrue
        @($script:log | Where-Object { $_ -match '^(toggle|dropdown|Invoke-|restart)' }).Count | Should -Be 0
        $script:log | Should -Contain "registry One"
    }

    It "does what <name> of feature.json lists" -TestCases @(
        (Get-Content "$PSScriptRoot\..\config\feature.json" -Raw | ConvertFrom-Json).PSObject.Properties |
            Where-Object { $_.Value.Type -eq "CheckBox" } | ForEach-Object { @{ name = $_.Name } }
    ) {
        $entry = $features.$name
        Invoke-FeatureEntry -Name $name 6>$null
        $expected = 0
        if ($entry.PSObject.Properties.Name -contains 'InvokeScript') { $expected += @($entry.InvokeScript).Count }
        if ($entry.PSObject.Properties.Name -contains 'feature') {
            $expected += @($entry.feature).Count
            foreach ($feature in $entry.feature) { $script:log | Should -Contain "feature $feature" }
        }
        $expected | Should -BeGreaterThan 0
        $script:log.Count | Should -Be $expected
    }

    It "goes on after a Windows feature this edition does not have" {
        $sync.configs.feature = '{ "F": { "Type": "CheckBox", "Content": "F", "feature": [ "Missing", "Present" ] } }' | ConvertFrom-Json
        try { Invoke-FeatureEntry -Name F 3>$null 6>$null } finally { $sync.configs.feature = $features }
        $script:log | Should -Be @("feature Present")
    }

    It "lists only the switches and dropdowns that differ, and skips what is unknown" {
        $config = '{ "toggles": { "ToggleB": true, "ToggleA": true, "ToggleNone": true, "DblOne": true }, "dropdowns": { "ComboC": "Nonsense" } }' | ConvertFrom-Json
        $warnings = @()
        $changes = @(Get-TweakSwitchChanges -Config $config -WarningVariable warnings -WarningAction SilentlyContinue)
        @($changes.Name) | Should -Be @("ToggleB")
        $warnings.Count | Should -Be 3
        $wrongType = '{ "toggles": { "ToggleA": "yes" } }' | ConvertFrom-Json
        @(Get-TweakSwitchChanges -Config $wrongType 3>$null).Count | Should -Be 0
    }

    It "exports states that need no change on the same PC" {
        $states = Get-TweakSwitchStates | ConvertTo-Json -Depth 5 | ConvertFrom-Json
        $states.toggles.ToggleA | Should -BeTrue
        $states.toggles.ToggleB | Should -BeFalse
        $states.dropdowns.ComboC | Should -Be "Default"
        @(Get-TweakSwitchChanges -Config $states).Count | Should -Be 0
    }

    It "reads the update mode <mode>" -TestCases @(
        @{ mode = "disable";  values = @{ NoAutoUpdate = 1; AUOptions = 1 } }
        @{ mode = "pause";    values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "2999-01-01T00:00:00Z" } }
        @{ mode = "default";  values = @{ PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" } }
        @{ mode = "security"; values = @{ DeferFeatureUpdatesPeriodInDays = 365; DeferQualityUpdatesPeriodInDays = 4; AUOptions = 4 } }
        @{ mode = "default";  values = @{} }
    ) {
        $script:updateValues = $values
        Mock Get-RegistryEntryValue { [PSCustomObject]@{ Exists = $script:updateValues.ContainsKey($Name); Value = $script:updateValues[$Name] } }
        Get-UpdateMode | Should -Be $mode
    }

    It "runs the handler of each update mode, and nothing for an unknown one" {
        foreach ($mode in "disable", "pause", "security", "default", "fixes", "pauseExpired", "nonsense") { Invoke-UpdateMode -Mode $mode 3>$null }
        $script:log | Should -Be @("Invoke-UpdatesDisable", "Invoke-PauseUpdate", "Invoke-UpdatesSecurity", "Invoke-UpdatesDefault", "Invoke-FixesUpdate")
    }
}

Describe "Task notices" {
    BeforeAll {
        foreach ($name in "Get-BackgroundTaskContext", "Write-TaskWarning", "Complete-BackgroundTask", "Format-ResultSummary", "Show-TaskResults") {
            . "$PSScriptRoot\..\functions\private\helper\$name.ps1"
        }
        function Update-RestartNotice { }
        function Update-TaskFailures { param($Action, $Failed) }
        function Set-TaskStatusPanel { param($Text, $Percent, $Mode) $script:shown = @{ Text = $Text; Mode = $Mode } }
        function Show-TaskStatusNotice { param($Text, $Mode, $Seconds) $script:shown = @{ Text = $Text; Mode = $Mode; Seconds = $Seconds } }

        # A finished task as Start-BackgroundTask leaves it, with the given notices
        function New-FinishedTask { param([string[]]$Notices, [scriptblock]$OnComplete)
            $powershell = [powershell]::Create().AddScript("'done'")
            $handle = $powershell.BeginInvoke()
            $null = $handle.AsyncWaitHandle.WaitOne(10000)
            $list = New-Object System.Collections.ArrayList
            foreach ($notice in $Notices) { $null = $list.Add($notice) }
            @{ Context = @{ Name = "Test"; Status = "Completed"; CancelRequested = $false; Notices = $list }; PowerShell = $powershell
               Handle = $handle; OnComplete = $OnComplete; State = $null; StartedAt = [DateTime]::Now; Shown = $false }
        }
    }

    AfterAll { Remove-Variable -Name BackgroundTaskContext -Scope Global -ErrorAction Ignore }

    It "keeps a warning once in the running task, and only warns outside one" {
        $global:BackgroundTaskContext = @{ Notices = (New-Object System.Collections.ArrayList) }
        Write-TaskWarning "No restore point." 3>$null
        Write-TaskWarning "No restore point." 3>$null
        @($global:BackgroundTaskContext.Notices) | Should -Be @("No restore point.")
        $global:BackgroundTaskContext = $null
        Write-TaskWarning "Skipped." 3>&1 | Should -Match "Skipped"
    }

    It "shows the notices when the task ends and passes them to OnComplete" {
        $script:BackgroundTask = New-FinishedTask -Notices "OneDrive was kept." -OnComplete { param($Task) $script:passed = $Task.Notices }
        Complete-BackgroundTask 6>$null
        $script:shown.Mode | Should -Be "Warning"
        $script:shown.Text | Should -Match "OneDrive was kept\.$"
        ($script:TaskPanelHideAt - [DateTime]::Now).TotalSeconds | Should -BeGreaterThan 20
        @($script:passed) | Should -Be @("OneDrive was kept.")
    }

    It "leaves the status bar of a quick task without notices hidden" {
        $script:BackgroundTask = New-FinishedTask -Notices @()
        Complete-BackgroundTask 6>$null
        $script:shown.Mode | Should -Be "Hidden"
    }

    It "adds the notices to the result summary" {
        Show-TaskResults -TaskName "Remove" -Action Removing -Results ([PSCustomObject]@{ Outcome = "Done" }) -Notices "No restore point."
        $script:shown.Text | Should -Be "Remove: 1 removed. No restore point."
        $script:shown.Mode | Should -Be "Warning"
        Show-TaskResults -TaskName "Remove" -Action Removing -Results ([PSCustomObject]@{ Outcome = "Done" })
        $script:shown.Text | Should -Be "Remove: 1 removed"
        $script:shown.Mode | Should -Be "Completed"
    }
}

Describe "Windows Update pause" {
    BeforeAll {
        foreach ($name in "private\config\Get-UpdatePauseExpiry", "private\config\Test-UpdatePauseLeftover", "private\config\Get-UpdatePauseButton",
                          "private\config\Initialize-UpdatePauseNotice", "private\config\Get-UpdateMode", "private\config\Invoke-UpdateMode",
                          "private\optimization\Get-RegistryEntryValue", "public\updates\Invoke-PauseUpdate", "public\config\Invoke-ExportConfig") {
            . "$PSScriptRoot\..\functions\$name.ps1"
        }
        # Stand-ins: these tests read and change nothing on the PC
        function Art { param($artN, $ch) }
        function Show-TaskStatusNotice { param($Text, $Mode = "Completed", $Seconds = 0) $script:notices.Add("$Mode $Text") }
        function Get-TweakSwitchStates { @{ toggles = @{}; dropdowns = @{} } }
        foreach ($name in "Invoke-UpdatesDisable", "Invoke-UpdatesSecurity", "Invoke-UpdatesDefault", "Invoke-FixesUpdate") {
            Set-Item "function:$name" { throw "must not run" }
        }
        $script:notices = New-Object System.Collections.Generic.List[string]
        $script:writes = New-Object System.Collections.Generic.List[object]
        $script:removed = New-Object System.Collections.Generic.List[string]
        $script:past = "2020-01-01T00:00:00Z"
        $script:future = "2999-01-01T00:00:00Z"
    }

    BeforeEach {
        $script:notices.Clear(); $script:writes.Clear(); $script:removed.Clear()
        $script:registry = @{}
        $script:unreadable = @()
        Mock Get-RegistryEntryValue {
            if ($script:unreadable -contains $Name) { return $null }
            [PSCustomObject]@{ Exists = $script:registry.ContainsKey($Name); Value = $script:registry[$Name] }
        }
        Mock Test-Path { $false }
        Mock New-Item { $script:writes.Add([PSCustomObject]@{ Path = "$Path"; Name = ""; Value = $null }) }
        Mock Set-ItemProperty { $script:writes.Add([PSCustomObject]@{ Path = "$Path"; Name = "$Name"; Value = $Value }); $script:registry["$Name"] = $Value }
        Mock Remove-ItemProperty { $script:removed.Add("$Path\$Name"); $script:registry.Remove("$Name") }
    }

    It "pauses with the dates only: no NoAutoUpdate, no policy key, no output" {
        Invoke-PauseUpdate 6>$null | Should -BeNullOrEmpty
        @($script:writes | Where-Object { $_.Path -like "*\Policies\*" -or $_.Name -eq "NoAutoUpdate" }).Count | Should -Be 0
        $script:removed.Count | Should -Be 0
        @($script:writes | Where-Object { $_.Name } | ForEach-Object { $_.Name }) | Should -Be @("PauseUpdatesStartTime", "PauseUpdatesExpiryTime",
            "PauseFeatureUpdatesStartTime", "PauseFeatureUpdatesEndTime", "PauseQualityUpdatesStartTime", "PauseQualityUpdatesEndTime")
        ((Get-UpdatePauseExpiry) - [DateTime]::UtcNow).TotalDays | Should -BeGreaterThan 34.9
        ((Get-UpdatePauseExpiry) - [DateTime]::UtcNow).TotalDays | Should -BeLessThan 35.1
        Get-UpdateMode | Should -Be "pause"
    }

    It "writes dates Windows can read in the regional format <culture>" -TestCases @(@{ culture = "th-TH" }, @{ culture = "fi-FI" }) {
        $before = [System.Threading.Thread]::CurrentThread.CurrentCulture
        try {
            [System.Threading.Thread]::CurrentThread.CurrentCulture = [System.Globalization.CultureInfo]::new($culture)
            Invoke-PauseUpdate 6>$null
        } finally { [System.Threading.Thread]::CurrentThread.CurrentCulture = $before }
        $script:registry.PauseUpdatesExpiryTime | Should -Match '^20\d\d-\d\d-\d\dT\d\d:\d\d:\d\dZ$'
    }

    It "removes the policy of an earlier pause before the new dates: <case>" -TestCases @(
        @{ case = "pause ended";              values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" } }
        @{ case = "pause still runs";         values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "2999-01-01T00:00:00Z" } }
        @{ case = "with recommended updates"; values = @{ NoAutoUpdate = 1; AUOptions = 4; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" } }
    ) {
        $script:registry = $values
        Invoke-PauseUpdate 6>$null
        $script:removed | Should -Be @("HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU\NoAutoUpdate")
        Get-UpdateMode | Should -Be "pause"
    }

    It "leaves a NoAutoUpdate that is not from a pause: <case>" -TestCases @(
        @{ case = "no pause date";         values = @{ NoAutoUpdate = 1 };                                                                  unreadable = @() }
        @{ case = "unreadable pause date"; values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "soon" };                                unreadable = @() }
        @{ case = "updates disabled";      values = @{ NoAutoUpdate = 1; AUOptions = 1; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" }; unreadable = @() }
        @{ case = "AUOptions not read";    values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" };                unreadable = @("AUOptions") }
        @{ case = "value is 0";            values = @{ NoAutoUpdate = 0; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" };                unreadable = @() }
    ) {
        $script:registry = $values
        $script:unreadable = $unreadable
        Test-UpdatePauseLeftover | Should -BeFalse
        Invoke-PauseUpdate 6>$null
        $script:removed.Count | Should -Be 0
    }

    It "goes on with the pause when the policy cannot be removed" {
        $script:registry = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = $script:past }
        Mock Remove-ItemProperty { throw "access denied" }
        $warnings = @(Invoke-PauseUpdate 3>&1 6>$null)
        $warnings.Count | Should -Be 1
        "$($warnings[0])" | Should -Match "access denied"
        $script:writes.Name | Should -Contain "PauseUpdatesExpiryTime"
    }

    It "finds the leftover of an ended pause only" {
        $script:registry = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = $script:past }
        Test-UpdatePauseLeftover | Should -BeTrue
        $script:registry.PauseUpdatesExpiryTime = $script:future
        Test-UpdatePauseLeftover | Should -BeFalse
        Test-UpdatePauseLeftover -IncludeActive | Should -BeTrue
        $script:registry = @{ PauseUpdatesExpiryTime = $script:past }
        Test-UpdatePauseLeftover | Should -BeFalse
        $script:writes.Count + $script:removed.Count | Should -Be 0
    }

    It "reads the update mode <mode>: <case>" -TestCases @(
        @{ mode = "pauseExpired"; case = "ended pause";               values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" } }
        @{ mode = "pauseExpired"; case = "ended pause, recommended";  values = @{ NoAutoUpdate = 1; AUOptions = 4; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z"; DeferFeatureUpdatesPeriodInDays = 365; DeferQualityUpdatesPeriodInDays = 4 } }
        @{ mode = "disable";      case = "disabled after a pause";    values = @{ NoAutoUpdate = 1; AUOptions = 1; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" } }
        @{ mode = "pause";        case = "new pause, dates only";     values = @{ PauseUpdatesExpiryTime = "2999-01-01T00:00:00Z" } }
        @{ mode = "security";     case = "ended pause, dates only";   values = @{ PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z"; DeferFeatureUpdatesPeriodInDays = 365; DeferQualityUpdatesPeriodInDays = 4 } }
        @{ mode = "default";      case = "policy without pause date"; values = @{ NoAutoUpdate = 1 } }
    ) {
        $script:registry = $values
        Get-UpdateMode | Should -Be $mode
    }

    It "names a button of the UPDATES tab that removes the policy: <label>" -TestCases @(
        @{ label = "Restore defaults";  handler = "Invoke-UpdatesDefault";  values = @{} }
        @{ label = "Apply recommended"; handler = "Invoke-UpdatesSecurity"; values = @{ DeferFeatureUpdatesPeriodInDays = 365; DeferQualityUpdatesPeriodInDays = 4 } }
    ) {
        $script:registry = $values
        Get-UpdatePauseButton | Should -Be $label
        # Read as text: the label is in the window, its action is the handler, and the handler names the value
        $button = [regex]::Match([System.IO.File]::ReadAllText("$PSScriptRoot\..\xaml\MainWindow.xaml"), "<Button Name=`"(\w+)`" Content=`"$label`"")
        $button.Success | Should -BeTrue
        [System.IO.File]::ReadAllText("$PSScriptRoot\..\scripts\main.ps1") | Should -Match "'wpf_$($button.Groups[1].Value)'\s*=.*$handler"
        [System.IO.File]::ReadAllText("$PSScriptRoot\..\functions\public\updates\$handler.ps1") | Should -Match '"NoAutoUpdate"'
    }

    It "tells the user about the leftover and changes nothing" {
        $script:registry = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = $script:past }
        $warnings = @(Initialize-UpdatePauseNotice 3>&1)
        "$($warnings[0])" | Should -Match "'Restore defaults'"
        $script:notices.Count | Should -Be 1
        $script:notices[0] | Should -Match "^Warning .*'Restore defaults'"
        $script:writes.Count + $script:removed.Count | Should -Be 0

        $script:notices.Clear()
        $script:registry = @{ PauseUpdatesExpiryTime = $script:past }
        @(Initialize-UpdatePauseNotice 3>&1).Count | Should -Be 0
        $script:notices.Count | Should -Be 0
    }

    It "does not apply pauseExpired" {
        $warnings = @(Invoke-UpdateMode -Mode "pauseExpired" 3>&1)
        "$($warnings[0])" | Should -Match "Unknown update mode"
        $script:writes.Count + $script:removed.Count | Should -Be 0
    }

    It "exports <expected> for an update state and says when a pause has ended" -TestCases @(
        @{ expected = "no mode"; values = @{ NoAutoUpdate = 1; PauseUpdatesExpiryTime = "2020-01-01T00:00:00Z" }; notice = "^Warning .*without an update mode.*'Restore defaults'" }
        @{ expected = "pause";   values = @{ PauseUpdatesExpiryTime = "2999-01-01T00:00:00Z" };                   notice = "^Completed " }
    ) {
        $script:registry = $values
        $file = "$TestDrive\config.json"
        $dialog = [PSCustomObject]@{ Filter = ""; FileName = ""; DefaultExt = ""; Target = $file }
        $dialog | Add-Member -MemberType ScriptMethod -Name ShowDialog -Value { $this.FileName = $this.Target; $true }
        Mock New-Object { $dialog } -ParameterFilter { $TypeName -eq "Microsoft.Win32.SaveFileDialog" }
        $wpf_PkgMgrWinget = [PSCustomObject]@{ IsChecked = $true }
        $wpf_ddlDNS = [PSCustomObject]@{ SelectedItem = $null }
        $psform = [PSCustomObject]@{}
        $psform | Add-Member -MemberType ScriptMethod -Name FindName -Value { $null }
        $script:DynamicAppCheckBoxes = @{}
        $FeatureControlsBefore = Get-Variable -Name FeatureControls -Scope Global -ValueOnly -ErrorAction Ignore
        $global:FeatureControls = @{}
        $sync = @{ configs = @{ tweaks = [PSCustomObject]@{ DblNone = 1 }; feature = [PSCustomObject]@{ FeatureNone = 1 } } }

        try { $warnings = @(Invoke-ExportConfig 3>&1 6>$null) } finally { $global:FeatureControls = $FeatureControlsBefore }

        $config = Get-Content $file -Raw | ConvertFrom-Json
        if ($expected -eq "no mode") {
            $config.PSObject.Properties.Name | Should -Not -Contain "updates"
            "$($warnings[0])" | Should -Match "'Restore defaults'"
        } else {
            $config.updates.mode | Should -Be $expected
            $warnings.Count | Should -Be 0
        }
        $script:notices.Count | Should -Be 1
        $script:notices[0] | Should -Match $notice
    }
}

Describe "OneDrive removal check" {
    BeforeAll {
        foreach ($name in "Test-PathInside", "Find-CloudOnlyItem", "Get-OneDriveBlocker", "Get-OneDriveSkipReason", "Get-RegistryEntryValue") {
            . "$PSScriptRoot\..\functions\private\optimization\$name.ps1"
        }
        . "$PSScriptRoot\..\functions\private\helper\Invoke-Scripts.ps1"
        function Assert-TaskNotCancelled { }
        function Write-TaskWarning { param([string]$Message) $script:taskWarnings += $Message }

        # Only the cloud sync driver can set the real attribute, so Hidden stands in for it
        $script:standIn = [int][System.IO.FileAttributes]::Hidden

        function New-TestFolder { param([string[]]$File)
            $folder = Join-Path "$TestDrive" ([guid]::NewGuid().ToString("N"))
            $null = New-Item -ItemType Directory -Path $folder -Force
            foreach ($item in $File) { $null = New-Item -ItemType File -Path (Join-Path $folder $item) -Force }
            $folder
        }
        function Set-CloudOnly { param([string]$Path) [System.IO.File]::SetAttributes($Path, [System.IO.FileAttributes]::Hidden) }
    }

    It "compares paths by whole folder names" -ForEach @(
        @{ Path = "C:\Users\x\OneDrive\Desktop"; Inside = $true }
        @{ Path = "c:\users\X\onedrive\Desktop\"; Inside = $true }
        @{ Path = "C:\Users\x\OneDrive"; Inside = $true }
        @{ Path = "C:/Users/x/OneDrive/Desktop"; Inside = $true }
        @{ Path = "C:\Users\x\OneDrive2\Desktop"; Inside = $false }
        @{ Path = "C:\Users\x\OneDrive\..\Desktop"; Inside = $false }
        @{ Path = "C:\Users\x"; Inside = $false }
        @{ Path = "OneDrive\Desktop"; Inside = $false }
        @{ Path = ""; Inside = $false }
    ) {
        Test-PathInside -Path $Path -Parent "C:\Users\x\OneDrive" | Should -Be $Inside
        Test-PathInside -Path $Path -Parent "C:\Users\x\OneDrive\" | Should -Be $Inside
        Test-PathInside -Path $Path -Parent "" | Should -BeFalse
    }

    It "looks for RecallOnDataAccess by default" {
        foreach ($name in "Find-CloudOnlyItem", "Get-OneDriveBlocker") {
            $parameter = (Get-Command $name).ScriptBlock.Ast.Body.ParamBlock.Parameters | Where-Object { $_.Name.VariablePath.UserPath -eq "Attribute" }
            $parameter.DefaultValue.Value | Should -Be 4194304
        }
    }

    It "finds nothing in a folder with local files, an empty one and a missing one" {
        foreach ($folder in (New-TestFolder "a.txt", "sub\b.txt"), (New-TestFolder), "$TestDrive\missing") {
            $search = Find-CloudOnlyItem -Path $folder
            $search.Found | Should -BeNullOrEmpty
            $search.Unreadable | Should -BeNullOrEmpty
        }
    }

    It "finds a cloud-only file in a subfolder" {
        $folder = New-TestFolder "a.txt", "sub\deep\b.txt"
        Set-CloudOnly "$folder\sub\deep\b.txt"
        (Find-CloudOnlyItem -Path $folder -Attribute $standIn).Found | Should -Be "$folder\sub\deep\b.txt"
    }

    It "does not follow a junction" {
        $outside = New-TestFolder "a.txt"
        Set-CloudOnly "$outside\a.txt"
        $folder = New-TestFolder "b.txt"
        $null = New-Item -ItemType Junction -Path "$folder\link" -Value $outside
        try {
            (Find-CloudOnlyItem -Path $folder -Attribute $standIn).Found | Should -BeNullOrEmpty
        } finally {
            [System.IO.Directory]::Delete("$folder\link", $false)
        }
    }

    It "ignores a folder that disappears during the search" {
        $folder = New-TestFolder "a.txt", "gone\b.txt"
        # Called before each folder: the second call comes after "gone" was listed and before it is opened
        $script:calls = 0
        function Assert-TaskNotCancelled { $script:calls++; if ($script:calls -eq 2) { [System.IO.Directory]::Delete("$folder\gone", $true) } }
        $search = Find-CloudOnlyItem -Path $folder
        $calls | Should -Be 2
        $search.Found | Should -BeNullOrEmpty
        $search.Unreadable | Should -BeNullOrEmpty
    }

    It "reports a folder it cannot list" {
        $folder = New-TestFolder "closed\a.txt"
        $user = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $null = icacls.exe "$folder\closed" /deny "*${user}:(RD)"
        try {
            # Git Bash as administrator starts programs with the backup privilege on, which passes over the denial
            $listed = try { $null = [System.IO.Directory]::GetFiles("$folder\closed"); $true } catch { $false }
            if ($listed) { Set-ItResult -Skipped -Because "this process can read every folder"; return }
            $search = Find-CloudOnlyItem -Path $folder
            $search.Found | Should -BeNullOrEmpty
            $search.Unreadable | Should -Be "$folder\closed"
        } finally {
            $null = icacls.exe "$folder\closed" /reset
        }
    }

    It "treats a folder it cannot list as a reason, unless a cloud-only file is found too" {
        Mock Find-CloudOnlyItem { [PSCustomObject]@{ Found = $null; Unreadable = "C:\one\closed" } } -ParameterFilter { $Path -like "C:\one*" }
        Mock Find-CloudOnlyItem { [PSCustomObject]@{ Found = "C:\two\a.txt"; Unreadable = $null } } -ParameterFilter { $Path -like "C:\two*" }
        $blocker = Get-OneDriveBlocker -Root "C:\one"
        $blocker.Kind | Should -Be "Unreadable"
        $blocker.Items | Should -Be @("C:\one\closed")
        (Get-OneDriveBlocker -Root "C:\one", "C:\two").Kind | Should -Be "CloudOnly"
    }

    It "names the backed-up folders, and ignores empty and repeated OneDrive folders" {
        $root = New-TestFolder "a.txt"
        $folders = [ordered]@{ Desktop = "$root\Desktop"; Documents = "${root}2\Documents"; Pictures = "$root\Pictures" }
        $blockers = @(Get-OneDriveBlocker -Root "", $null, $root, "$root\" -UserFolder $folders)
        $blockers.Count | Should -Be 1
        $blockers[0].Kind | Should -Be "FolderBackup"
        $blockers[0].Items | Should -Be @("Desktop", "Pictures")
    }

    It "returns nothing when OneDrive is not in use" {
        Get-OneDriveBlocker -Root $null, "" -UserFolder @{ Desktop = "C:\Users\x\Desktop" } | Should -BeNullOrEmpty
        Get-OneDriveBlocker -Root (New-TestFolder "a.txt") -UserFolder @{ Desktop = "C:\Users\x\Desktop" } | Should -BeNullOrEmpty
    }

    Context "reading this user's folders" {
        BeforeEach {
            $script:savedEnv = @{}
            foreach ($name in "OneDrive", "OneDriveConsumer", "OneDriveCommercial") {
                $savedEnv[$name] = [Environment]::GetEnvironmentVariable($name)
                [Environment]::SetEnvironmentVariable($name, $null)
            }
            $Env:OneDriveCommercial = New-TestFolder "a.txt"
        }
        AfterEach {
            foreach ($name in $savedEnv.Keys) { [Environment]::SetEnvironmentVariable($name, $savedEnv[$name]) }
        }

        It "expands the registry text and says what to do first" {
            Mock Get-RegistryEntryValue { [PSCustomObject]@{ Exists = $true; Value = "%OneDriveCommercial%\Documents" } } -ParameterFilter { $Name -eq "Personal" }
            Mock Get-RegistryEntryValue { [PSCustomObject]@{ Exists = $true; Value = "%USERPROFILE%\$Name" } }
            $reason = Get-OneDriveSkipReason
            $reason | Should -Match "backs up Documents:"
            $reason | Should -Match "turn off folder backup"
        }

        It "returns nothing when the folders are in their default places" {
            Mock Get-RegistryEntryValue { [PSCustomObject]@{ Exists = $false; Value = $null } }
            Get-OneDriveSkipReason | Should -BeNullOrEmpty
        }

        It "tells how to download cloud-only files" {
            Mock Get-RegistryEntryValue { [PSCustomObject]@{ Exists = $false; Value = $null } }
            Mock Find-CloudOnlyItem { [PSCustomObject]@{ Found = "C:\x"; Unreadable = $null } }
            Get-OneDriveSkipReason | Should -Match "Always keep on this device"
        }

        It "throws when the registry cannot be read" {
            Mock Get-RegistryEntryValue { $null }
            { Get-OneDriveSkipReason } | Should -Throw
        }
    }

    Context "the DblOneDrive script" {
        BeforeAll {
            $tweaks = Get-Content "$PSScriptRoot\..\config\tweaks.json" -Raw | ConvertFrom-Json
            $script:removal = @($tweaks.DblOneDrive.InvokeScript)

            # Every command the script uses after the check. Each one records its name and stops the script.
            foreach ($name in "Test-Path", "Join-Path", "Get-Acl", "Set-Acl", "icacls", "Start-Process", "Get-Process", "Stop-Process",
                "Invoke-ExplorerUpdate", "Remove-Item", "Get-ItemPropertyValue", "Get-ChildItem", "Set-Service") {
                Set-Item -Path "function:$name" -Value ([scriptblock]::Create("`$script:reached += '$name'; throw 'The test must not reach $name.'"))
            }
        }
        BeforeEach {
            $script:reached = @()
            $script:taskWarnings = @()
            $script:savedOneDrive = $Env:OneDrive
            # Not empty, so the first command after the check is Test-Path, whose stub stops the script
            $Env:OneDrive = "$TestDrive\OneDrive"
        }
        AfterEach { $Env:OneDrive = $savedOneDrive }

        It "stops before any change when the check finds a reason" {
            function Get-OneDriveSkipReason { "OneDrive was not removed. Reason." }
            $removal.Count | Should -Be 1
            Invoke-Scripts -Name "Remove OneDrive" -Script $removal[0] 3>$null
            $taskWarnings | Should -Be @("OneDrive was not removed. Reason.")
            $reached | Should -BeNullOrEmpty
        }

        It "stops before any change when the check fails, also with errors hidden" {
            function Get-OneDriveSkipReason { throw "broken" }
            foreach ($preference in "Continue", "SilentlyContinue") {
                $script:taskWarnings = @()
                $ErrorActionPreference = $preference
                Invoke-Scripts -Name "Remove OneDrive" -Script $removal[0] 3>$null
                $ErrorActionPreference = "Stop"
                $taskWarnings.Count | Should -Be 1
                $reached | Should -BeNullOrEmpty
            }
        }

        It "goes on when nothing is in the way" {
            function Get-OneDriveSkipReason { }
            Invoke-Scripts -Name "Remove OneDrive" -Script $removal[0] 3>$null
            $taskWarnings | Should -BeNullOrEmpty
            $reached | Should -Be @("Test-Path")
        }
    }
}

Describe "Restore point" {
    BeforeAll {
        foreach ($name in "helper\Test-Administrator", "helper\Set-RestorePoint") {
            . "$PSScriptRoot\..\functions\private\$name.ps1"
        }
        function Write-TaskWarning { param($Message) }
        $newPoint = { param($Number, $Date)
            [PSCustomObject]@{ SequenceNumber = $Number; CreationTime = $(if ($Date) { [System.Management.ManagementDateTimeConverter]::ToDmtfDateTime($Date) }) } }
    }

    # Everything that reaches Windows is mocked: these tests change nothing on the PC
    BeforeEach {
        $script:points = @((& $newPoint 1 (Get-Date).AddDays(-3)), (& $newPoint 2 $null))
        $script:enableCode = 0
        $script:createCode = 0
        $script:createsPoint = $true
        Mock Test-Administrator { $true }
        Mock Write-TaskWarning { }
        Mock Get-ItemProperty { [PSCustomObject]@{ SystemRestorePointCreationFrequency = 0 } }
        Mock Set-ItemProperty { }
        Mock Get-CimInstance { $script:points }
        Mock Invoke-CimMethod {
            if ($MethodName -eq "Enable") { return [PSCustomObject]@{ ReturnValue = $script:enableCode } }
            if ($script:createsPoint) { $script:points += & $newPoint 3 (Get-Date) }
            [PSCustomObject]@{ ReturnValue = $script:createCode }
        }
    }

    It "creates one and returns only true" {
        $result = @(Set-RestorePoint 6>$null)
        $result.Count | Should -Be 1
        $result[0] | Should -BeOfType [bool]
        $result[0] | Should -BeTrue
        Should -Invoke Invoke-CimMethod -Times 1 -Exactly -ParameterFilter { $MethodName -eq "Enable" -and $Arguments.Drive -eq "$env:SystemDrive\" }
        Should -Invoke Invoke-CimMethod -Times 1 -Exactly -ParameterFilter { $MethodName -eq "CreateRestorePoint" -and $Arguments.RestorePointType -eq 12 -and $Arguments.EventType -eq 100 }
        Should -Invoke Set-ItemProperty -Times 0 -Exactly -Because "the limit is off already"
        Should -Invoke Write-TaskWarning -Times 0 -Exactly
    }

    It "creates the first one on a PC that has none" {
        $script:points = @()
        Set-RestorePoint 6>$null | Should -BeTrue
    }

    It "turns off the limit of one per 24 hours when it is not set" {
        Mock Get-ItemProperty { }
        Set-RestorePoint 6>$null | Should -BeTrue
        Should -Invoke Set-ItemProperty -Times 1 -Exactly -ParameterFilter { $Name -eq "SystemRestorePointCreationFrequency" -and $Value -eq "0" }
    }

    It "returns true and creates none when there is one from today" {
        $script:points += & $newPoint 3 (Get-Date)
        $result = @(Set-RestorePoint 6>$null)
        $result.Count | Should -Be 1
        $result[0] | Should -BeTrue
        Should -Invoke Invoke-CimMethod -Times 0 -Exactly -ParameterFilter { $MethodName -eq "CreateRestorePoint" }
        Should -Invoke Write-TaskWarning -Times 0 -Exactly
    }

    It "returns false and warns once when <case>" -TestCases @(
        @{ case = "Windows reports an error";                enable = 0;    create = 1058; creates = $false; text = "error 1058" }
        @{ case = "Windows says done but creates none";      enable = 0;    create = 0;    creates = $false; text = "skipped" }
        @{ case = "System Restore can not be turned on";     enable = 1058; create = 1058; creates = $false; text = "could not be turned on" }
    ) {
        $script:enableCode = $enable
        $script:createCode = $create
        $script:createsPoint = $creates
        $result = @(Set-RestorePoint 6>$null)
        $result.Count | Should -Be 1
        $result[0] | Should -BeOfType [bool]
        $result[0] | Should -BeFalse
        Should -Invoke Write-TaskWarning -Times 1 -Exactly
        Should -Invoke Write-TaskWarning -Times 1 -Exactly -ParameterFilter { $Message -match $text }
    }

    It "returns false and warns once when the calls to Windows throw" {
        Mock Invoke-CimMethod { throw "timed out" }
        $result = @(Set-RestorePoint 6>$null)
        $result.Count | Should -Be 1
        $result[0] | Should -BeFalse
        Should -Invoke Write-TaskWarning -Times 1 -Exactly
    }

    It "touches nothing without administrator rights" {
        Mock Test-Administrator { $false }
        $result = @(Set-RestorePoint 6>$null)
        $result.Count | Should -Be 1
        $result[0] | Should -BeFalse
        Should -Invoke Write-TaskWarning -Times 1 -Exactly
        Should -Invoke Invoke-CimMethod -Times 0 -Exactly
        Should -Invoke Set-ItemProperty -Times 0 -Exactly
    }
}

Describe "Restore point before -Preset" {
    BeforeAll {
        foreach ($name in "private\debloat\Start-AppxRemovalTask", "private\installs\Start-PackageTask", "public\config\Invoke-ApplyPreset") {
            . "$PSScriptRoot\..\functions\$name.ps1"
        }
        # Stand-ins that only note what would run: these tests change nothing on the PC
        $script:log = New-Object System.Collections.Generic.List[string]
        $script:BackgroundTask = $null
        $script:AppxDisplayNames = @{}
        # Runs the task inline, as headless mode does, and gives OnComplete a notice
        function Start-BackgroundTask { param($Name, $ArgumentList, $ScriptBlock, $OnComplete, $State)
            $result = @(& $ScriptBlock @ArgumentList)[-1]
            & $OnComplete ([PSCustomObject]@{ Name = $Name; Status = "Completed"; Result = $result; Notices = @("A notice."); State = $State })
        }
        function Set-RestorePoint { $script:log.Add("restore point"); $script:restoreResult }
        function Assert-TaskNotCancelled { $script:log.Add("cancel check") }
        function Write-TaskProgress { param($Status, $Step, $Total) $script:log.Add("progress $Status") }
        function Update-TaskFailures { }
        function Update-TweakSwitches { $script:log.Add("switches") }
        function Invoke-RemoveAppxPackages { param($Names) $script:log.Add("remove $(@($Names) -join ',')"); [PSCustomObject]@{ Name = "x"; Outcome = "Done"; Reason = ""; Item = "x" } }
        function Invoke-ManagePackages { param($Packages, $Manage) [PSCustomObject]@{ Name = "x"; Outcome = "Done"; Reason = ""; Item = "x" } }
        function Invoke-UninstallTeams { $script:log.Add("teams") }
        function Write-ResultSummary { param($Results, $Action) }
        function Show-TaskResults { param($TaskName, $Action, $Results, $Notices) $script:log.Add("results $(@($Results).Count) $Notices") }
        function Invoke-ApplyConfig { param($Config, $Source) $script:log.Add("apply $Source"); $true }
    }

    BeforeEach { $script:log.Clear(); $script:restoreResult = $true }

    It "is not made when the DEBLOAT tab removes apps, also not for Retry failed" {
        Start-AppxRemovalTask -Names "A", "B"
        @($script:log) | Should -Be @("remove A,B", "cancel check", "progress Removing Microsoft Teams", "teams", "switches", "results 1 A notice.")
        $script:log.Clear()
        Start-AppxRemovalTask -Names "A" -SkipTeams
        @($script:log) | Should -Be @("remove A", "switches", "results 1 A notice.")
    }

    It "passes the notices of an install task on to its results" {
        Start-PackageTask -Packages ([PSCustomObject]@{ Name = "Git" }) -Manage "Installing"
        @($script:log) | Should -Be @("results 1 A notice.")
    }

    It "is made once before -Preset applies its tweaks, which goes on when it returned <made>" -TestCases @(
        @{ made = $true }
        @{ made = $false }
    ) {
        $script:restoreResult = $made
        $presets = Get-Content "config\preset.json" -Raw | ConvertFrom-Json
        $sync = @{ configs = @{ preset = $presets } }
        $result = @(Invoke-ApplyPreset -Preset Fast 6>$null)
        $result.Count | Should -Be 1 -Because "closure.ps1 reads one answer"
        $result[0] | Should -BeTrue
        @($script:log) | Should -Be @("restore point", "apply Preset Fast")
        foreach ($list in $presets.PSObject.Properties) {
            $list.Value | Should -Not -Contain "DblSystemRestore" -Because "-Preset makes the restore point itself"
        }
    }

    It "is not made for a preset without tweaks" {
        $sync = @{ configs = @{ preset = [PSCustomObject]@{ fastPresetButton = @() } } }
        Invoke-ApplyPreset -Preset Fast -ErrorAction SilentlyContinue 2>$null 6>$null | Out-Null
        $script:log.Count | Should -Be 0
    }
}

Describe "Administrator rights" {
    BeforeAll {
        $startAst = [System.Management.Automation.Language.Parser]::ParseInput((Get-Content "scripts\start.ps1" -Raw), [ref]$null, [ref]$null)
        # The check at the top level of start.ps1, with its condition
        $adminCheck = @($startAst.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.IfStatementAst] })[0]
    }

    It "stops without the rights and says how to open an administrator terminal" {
        $adminCheck.Clauses[0].Item1.Extent.Text | Should -Match '^-not .*IsInRole.*Administrator'
        $output = & ([ScriptBlock]::Create('if ($true) ' + $adminCheck.Clauses[0].Item2.Extent.Text + '; "went on"')) 6>&1 | ForEach-Object { "$_" }
        $output | Should -Not -Contain 'went on'
        $output -join ' ' | Should -Match 'Terminal \(Admin\)'
    }

    It "stops with return, never with exit, before the log and the window" {
        @($startAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.ExitStatementAst] }, $true)).Count | Should -Be 0 -Because "exit closes the user's console in a run from memory"
        $adminCheck.Clauses[0].Item2.Statements[-1] | Should -BeOfType [System.Management.Automation.Language.ReturnStatementAst]
        foreach ($command in $startAst.FindAll({ param($node) $node -is [System.Management.Automation.Language.CommandAst] -and @('Add-Type', 'Start-Transcript') -contains $node.GetCommandName() }, $true)) {
            $command.Extent.StartOffset | Should -BeGreaterThan $adminCheck.Extent.EndOffset
        }
    }

    It "never asks for the rights itself" {
        @(Get-ChildItem "scripts" -Filter *.ps1 | Select-String -Pattern 'runas').Count | Should -Be 0 -Because "the user opens the administrator terminal"
    }

    It "has no warning bar for a window without the rights" {
        @(Get-ChildItem "scripts", "functions", "xaml" -Recurse -File | Select-String -Pattern 'ElevatorStatus|ElevatorMode').Count | Should -Be 0
    }
}

Describe "Disable Telemetry" {
    BeforeAll {
        . "$PWD\functions\private\optimization\Get-RegistryEntryValue.ps1"
        . "$PWD\functions\private\optimization\Set-RegistryValue.ps1"
        . "$PWD\functions\private\optimization\Reset-OldTelemetryValues.ps1"

        $script:fakeValues = @{}
        $script:written = @{}
        Mock Get-RegistryEntryValue {
            if ($script:fakeValues.ContainsKey($Name)) { return [PSCustomObject]@{ Exists = $true; Value = $script:fakeValues[$Name] } }
            [PSCustomObject]@{ Exists = $false; Value = $null }
        }
        Mock Set-RegistryValue { $script:written[$Name] = "$Type $Value" }
    }

    BeforeEach {
        $script:fakeValues = @{}
        $script:written = @{}
    }

    It "puts back the defaults after an earlier release: <case>" -TestCases @(
        @{ case = "applied"; values = @{ SystemResponsiveness = 0; NetworkThrottlingIndex = 4294967295; IRPStackSize = 30; ContentDeliveryAllowed = 0; MenuShowDelay = 1; Start = 2 }
           expected = @{ SystemResponsiveness = "DWord 20"; NetworkThrottlingIndex = "DWord 10"; IRPStackSize = "DWord <RemoveEntry>"; ContentDeliveryAllowed = "DWord 1"; MenuShowDelay = "String 400" } }
        @{ case = "undone"; values = @{ SystemResponsiveness = 1; NetworkThrottlingIndex = 1; IRPStackSize = 20; ContentDeliveryAllowed = 1; MenuShowDelay = 1; Start = 1 }
           expected = @{ SystemResponsiveness = "DWord 20"; NetworkThrottlingIndex = "DWord 10"; IRPStackSize = "DWord <RemoveEntry>"; MenuShowDelay = "String 400"; Start = "DWord 2" } }
    ) {
        $script:fakeValues = $values
        Reset-OldTelemetryValues
        $script:written.Count | Should -Be $expected.Count
        foreach ($name in $expected.Keys) { $script:written[$name] | Should -Be $expected[$name] -Because $name }
    }

    It "changes nothing when <case>" -TestCases @(
        @{ case = "the values are missing"; values = @{} }
        @{ case = "Windows has its defaults"; values = @{ SystemResponsiveness = 20; NetworkThrottlingIndex = 10; ContentDeliveryAllowed = 1; MenuShowDelay = "400"; Start = 2 } }
        @{ case = "the separate tweaks are applied"; values = @{ SystemResponsiveness = 10; NetworkThrottlingIndex = 4294967295; IRPStackSize = 30; MenuShowDelay = "200"; Start = 2 } }
    ) {
        $script:fakeValues = $values
        Reset-OldTelemetryValues
        $script:written.Count | Should -Be 0
    }

    It "shares no registry value with another checkbox or switch" {
        $tweaks = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        $own = @($tweaks.DblTelemetry.registry | ForEach-Object { "$($_.Path)\$($_.Name)" })
        foreach ($prop in $tweaks.PSObject.Properties) {
            if ($prop.Name -eq "DblTelemetry" -or $prop.Value.Type -eq "ComboBox" -or $prop.Value.PSObject.Properties.Name -notcontains 'registry') { continue }
            foreach ($entry in @($prop.Value.registry)) {
                $own | Should -Not -Contain "$($entry.Path)\$($entry.Name)" -Because "$($prop.Name) sets it too"
            }
        }
    }

    It "has a control in the XAML for every tweak in tweaks.json" {
        $xaml = Get-Content "xaml\MainWindow.xaml" -Raw
        foreach ($name in (Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json).PSObject.Properties.Name) {
            $xaml | Should -Match "Name=`"$name`""
        }
    }
}

Describe "Tweak values" {
    BeforeAll {
        . "$PSScriptRoot\..\functions\private\optimization\Get-TweakToggleState.ps1"
        $tweaks = Get-Content "config\tweaks.json" -Raw | ConvertFrom-Json
        $script:appInstalled = $true
        function Test-AppxInstalled { param($Name) $script:appInstalled }    # not the state of this PC
        $testKey = "HKCU:\Software\win11deb-test"
        New-Item -Path $testKey -Force | Out-Null
    }
    AfterAll {
        Remove-Item -Path "HKCU:\Software\win11deb-test" -Recurse -Force -ErrorAction SilentlyContinue
    }

    It "reads the switch <name>: off when the value is missing, else what the registry holds" -TestCases @(
        @{ name = "ToggleVerboseLogon" }
        @{ name = "ToggleDetailedBSoD" }
        @{ name = "ToggleEndTask" }
    ) {
        $entry = $tweaks.$name | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        foreach ($reg in $entry.registry) { $reg.Path = "$testKey\$name" }
        $first = $entry.registry[0]

        Get-TweakToggleState -Entry $entry | Should -BeFalse
        New-Item -Path $first.Path -Force | Out-Null
        Set-ItemProperty -Path $first.Path -Name $first.Name -Type DWord -Value $first.Value
        Get-TweakToggleState -Entry $entry | Should -BeTrue
        Set-ItemProperty -Path $first.Path -Name $first.Name -Type DWord -Value $first.OriginalValue
        Get-TweakToggleState -Entry $entry | Should -BeFalse
    }

    It "reads the Widgets switch: <case>" -TestCases @(
        @{ case = "nothing set"; values = @{}; on = $true }
        @{ case = "hidden by the policy Allow widgets"; values = @{ AllowNewsAndInterests = 0; TaskbarDa = 1 }; on = $false }
        @{ case = "hidden in the Settings app"; values = @{ AllowNewsAndInterests = 1; TaskbarDa = 0 }; on = $false }
        @{ case = "shown in the Settings app"; values = @{ TaskbarDa = 1 }; on = $true }
    ) {
        $entry = $tweaks.ToggleTaskbarWidgets | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        $path = "$testKey\Widgets"
        Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
        New-Item -Path $path -Force | Out-Null
        foreach ($reg in $entry.registry) { $reg.Path = $path }
        foreach ($name in $values.Keys) { Set-ItemProperty -Path $path -Name $name -Type DWord -Value $values[$name] }
        Get-TweakToggleState -Entry $entry | Should -Be $on
    }

    It "the Widgets switch goes through the Group Policy only, and follows the result" {
        foreach ($name in "Set-TweakToggle", "Set-RegistryValue", "Get-RegistryEntryValue") {
            . "$PSScriptRoot\..\functions\private\optimization\$name.ps1"
        }
        function Invoke-Scripts { param($Name, $Script) }
        function Request-Restart { param($Reason, $TweakNames) }
        $script:warned = @()
        function Write-TaskWarning { param($Message) $script:warned += $Message }
        # Stand-in: does on the test key what Windows does once the policy is applied
        $script:policies = @()
        function Set-GroupPolicyValue {
            param($Path, $Name, $Value)
            $script:policies += "$Name $Value"
            if ($Value -eq "<RemoveEntry>") { Remove-ItemProperty -Path $Path -Name $Name } else { Set-ItemProperty -Path $Path -Name $Name -Type DWord -Value $Value }
        }

        $entry = $tweaks.ToggleTaskbarWidgets | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        $path = "$testKey\WidgetsWrite"
        New-Item -Path $path -Force | Out-Null
        foreach ($reg in $entry.registry) { $reg.Path = $path }
        $sync = @{ configs = @{ tweaks = [PSCustomObject]@{ ToggleTaskbarWidgets = $entry } } }

        Set-TweakToggle -Name ToggleTaskbarWidgets -IsOn $false 6>$null
        Get-TweakToggleState -Entry $entry | Should -BeFalse
        Set-TweakToggle -Name ToggleTaskbarWidgets -IsOn $true 6>$null
        Get-TweakToggleState -Entry $entry | Should -BeTrue
        $script:policies | Should -Be @("AllowNewsAndInterests 0", "AllowNewsAndInterests <RemoveEntry>")
        (Get-Item $path).GetValueNames() | Should -BeNullOrEmpty
        $script:warned | Should -BeNullOrEmpty
    }

    It "the Widgets switch is off, and cannot be turned on, while Widgets are not installed" {
        . "$PSScriptRoot\..\functions\private\optimization\Set-TweakToggle.ps1"
        $script:warned = @()
        $script:changed = 0
        function Write-TaskWarning { param($Message) $script:warned += $Message }
        function Set-GroupPolicyValue { param($Path, $Name, $Value) $script:changed++ }
        function Invoke-Scripts { param($Name, $Script) $script:changed++ }

        $entry = $tweaks.ToggleTaskbarWidgets | ConvertTo-Json -Depth 10 | ConvertFrom-Json
        $path = "$testKey\WidgetsApp"
        New-Item -Path $path -Force | Out-Null
        Set-ItemProperty -Path $path -Name "TaskbarDa" -Type DWord -Value 1
        foreach ($reg in $entry.registry) { $reg.Path = $path }
        $sync = @{ configs = @{ tweaks = [PSCustomObject]@{ ToggleTaskbarWidgets = $entry } } }

        Get-TweakToggleState -Entry $entry | Should -BeTrue
        try {
            $script:appInstalled = $false
            Get-TweakToggleState -Entry $entry | Should -BeFalse
            Set-TweakToggle -Name ToggleTaskbarWidgets -IsOn $true 6>$null
        } finally { $script:appInstalled = $true }
        $script:changed | Should -Be 0
        @($script:warned).Count | Should -Be 1
        $script:warned[0] | Should -Match "Remove Widgets"
    }

    It "defines no class in a tweak script, which fails when another script has defined it" {
        foreach ($prop in $tweaks.PSObject.Properties) {
            foreach ($field in "InvokeScript", "UndoScript", "DetectScript") {
                if ($prop.Value.PSObject.Properties.Name -notcontains $field) { continue }
                @($prop.Value.$field) -join "`n" | Should -Not -Match "Add-Type" -Because "$($prop.Name) $field must use Invoke-LoadNativeMethods"
            }
        }
    }

    It "compiles the Group Policy class" {
        . "$PSScriptRoot\..\functions\private\helper\NativeMethods.ps1"
        Invoke-LoadNativeMethods -Type GroupPolicy
        "LocalGroupPolicy" -as [type] | Should -Not -BeNullOrEmpty
    }

    It "Set-TweakToggle skips read-only values, and warns when the state did not change" {
        foreach ($name in "Set-TweakToggle", "Set-RegistryValue", "Get-RegistryEntryValue") {
            . "$PSScriptRoot\..\functions\private\optimization\$name.ps1"
        }
        function Request-Restart { param($Reason, $TweakNames) }
        $script:warned = @()
        function Write-TaskWarning { param($Message) $script:warned += $Message }

        $path = "$testKey\Toggle"
        New-Item -Path $path -Force | Out-Null
        $sync = @{ configs = @{ tweaks = [PSCustomObject]@{
            ToggleOne = [PSCustomObject]@{ Content = "One"; registry = @([PSCustomObject]@{ Path = $path; Name = "One"; Type = "DWord"; Value = "<RemoveEntry>"; OriginalValue = "1"; DefaultState = "true" }) }
            ToggleTwo = [PSCustomObject]@{ Content = "Two"; registry = @([PSCustomObject]@{ Path = $path; Name = "Two"; Type = "DWord"; Value = "1"; OriginalValue = "0"; DefaultState = "true"; ReadOnly = $true }) }
        } } }

        Set-TweakToggle -Name ToggleOne -IsOn $false 6>$null
        (Get-Item $path).GetValue("One") | Should -Be 1
        Set-TweakToggle -Name ToggleOne -IsOn $true 6>$null
        (Get-Item $path).GetValueNames() | Should -BeNullOrEmpty
        $script:warned | Should -BeNullOrEmpty

        Set-TweakToggle -Name ToggleTwo -IsOn $false 6>$null
        (Get-Item $path).GetValueNames() | Should -BeNullOrEmpty
        @($script:warned).Count | Should -Be 1
    }

    It "has no registry name or path with a space at the start or end" {
        foreach ($prop in $tweaks.PSObject.Properties) {
            if ($prop.Value.PSObject.Properties.Name -notcontains 'registry') { continue }
            foreach ($reg in @($prop.Value.registry)) {
                $reg.Name | Should -BeExactly $reg.Name.Trim() -Because $prop.Name
                $reg.Path | Should -BeExactly $reg.Path.Trim() -Because $prop.Name
            }
        }
    }

    It "Undo of Disable Windows Sounds gives each event the sound of its .Default key" {
        $root = "$testKey\Sounds"
        foreach ($sound in "SystemHand", "NoSound") {
            New-Item -Path "$root\$sound\.Current", "$root\$sound\.Default" -Force | Out-Null
            Set-ItemProperty -Path "$root\$sound\.Current" -Name "(Default)" -Value "wrong"
        }
        Set-ItemProperty -Path "$root\SystemHand\.Default" -Name "(Default)" -Value "C:\Windows\media\test.wav"

        # Only the part that restores the sounds, on the test key
        $script = ($tweaks.DblWindowsSound.UndoScript -join "`n") -replace "(?s)# Broadcast.*$", ""
        $script = $script.Replace("HKCU:\AppEvents\Schemes\Apps\.Default", $root)
        $script | Should -Match ([regex]::Escape($root))
        & ([scriptblock]::Create($script))

        (Get-Item -LiteralPath "$root\SystemHand\.Current").GetValue("") | Should -Be "C:\Windows\media\test.wav"
        (Get-Item -LiteralPath "$root\NoSound\.Current").GetValue("") | Should -Be ""
    }

    It "leaves the services that Windows ships disabled alone, and Services - Default disables them" {
        foreach ($name in "RemoteRegistry", "RemoteAccess", "ssh-agent", "NetTcpPortSharing") {
            $tweaks.DblServicesManual.service.Name | Should -Not -Contain $name
            ($tweaks.DblServicesDefault.service | Where-Object { $_.Name -eq $name }).StartupType | Should -Be "Disabled"
        }
        $tweaks.DblServicesManual.service.Name | Should -Not -Contain "lfsvc" -Because "only Disable Location Tracking changes it"
    }

    It "writes a full accent palette (8 colors of 4 bytes)" {
        $line = @($tweaks.DblPersonalize.InvokeScript | Where-Object { $_ -match "AccentPalette" })[0]
        [regex]::Matches($line, "0x[0-9A-F]{2}").Count | Should -Be 32
    }
}
