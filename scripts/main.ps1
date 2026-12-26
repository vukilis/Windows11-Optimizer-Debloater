$ErrorActionPreference = 'SilentlyContinue'

# Functions that exist before this script defines any, with their script blocks: built-in and profile
# functions, and functions left over from an earlier run in the same console (`iwr ... | iex` defines
# them in the global scope, so they outlive the run). Initialize-BackgroundTasks copies every function
# this run defines into the background runspace: one that is not listed here, or that has a new script
# block because this run defined it again.
$script:BaselineFunctions = @{}
Get-ChildItem -Path Function: | ForEach-Object { $script:BaselineFunctions[$_.Name] = $_.ScriptBlock }

$xamlFile = $null
$branch = "dev"

if ($PSScriptRoot) {
    $xamlFile = Join-Path $PSScriptRoot "..\xaml\MainWindow.xaml"
    if (-not (Test-Path $xamlFile)) {
        $xamlFile = Join-Path $PSScriptRoot "xaml\MainWindow.xaml"
    }
}
if (-not $xamlFile -or -not (Test-Path $xamlFile)) {
    $xamlFile = "MainWindow.xaml"
}

if (Test-Path $xamlFile) {
    $inputXAML = Get-Content -Path $xamlFile -Raw
} else {
    $inputXAML = (new-object Net.WebClient).DownloadString("https://raw.githubusercontent.com/vukilis/Windows11-Optimizer-Debloater/$branch/xaml/MainWindow.xaml")
}
$inputXAML=$inputXAML -replace 'mc:Ignorable="d"', '' -replace 'x:N', "N" -replace '^<Win.*', '<Window'

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms

[XML]$XAML=$inputXAML

$reader = New-Object System.Xml.XmlNodeReader $XAML
try {
    $psform=[Windows.Markup.XamlReader]::Load($reader)
}
catch [System.Management.Automation.MethodInvocationException] {
    Write-Warning "We ran into a problem with the XAML code.  Check the syntax for this control..."
    write-host $error[0].Exception.Message -ForegroundColor Red
    If ($error[0].Exception.Message -like "*button*") {
        write-warning "Ensure your &lt;button in the `$inputXML does NOT have a Click=ButtonClick property.  PS can't handle this`n`n`n`n"
    }
}
catch {
    ### If it broke some other way <img draggable="false" role="img" class="emoji" alt="😀" src="https://s0.wp.com/wp-content/mu-plugins/wpcom-smileys/twemoji/2/svg/1f600.svg">
    Write-Host "Unable to load Windows.Markup.XamlReader. Double-check syntax and ensure .net is installed."
}

$xaml.SelectNodes("//*[@Name]") | ForEach-Object {
    try {
        Set-Variable -Name "wpf_$($_.Name)" -Value $psform.FindName($_.Name) -ErrorAction Stop
    }
    catch {
        throw
    }
}

$wpf_AppVersion.Content = $ScriptVersion
# The logos (Icon, SidebarLogo, LogoAbout) follow the Windows theme: see Set-AppTheme

function Invoke-CloseButton {
    <#
    .SYNOPSIS
        Close application

    .PARAMETER Button
    #>

    # The Closing handler (Initialize-BackgroundTasks) may keep the window open while a task runs
    $psform.Close()
}
function Invoke-MinButton {
    <#
    .SYNOPSIS
        Minimize application

    .PARAMETER Button
    #>

    $psform.WindowState = 'Minimized'
    #Write-Host "Minimize!"
}
function Invoke-MaxButton {
    <#
    .SYNOPSIS
        Maximize application
    #>

    if ($psform.WindowState -eq 'Normal')
    {
        $psform.WindowState = 'Maximized'
        $maxMargin = New-Object Windows.Thickness -ArgumentList 5, 5, 5, 5
        $wpf_MainGrid.Margin = $maxMargin
    }
    else
    {
        $psform.WindowState = 'Normal'
        $maxMargin = New-Object Windows.Thickness -ArgumentList 0, 0, 0, 0
        $wpf_MainGrid.Margin = $maxMargin
    }
}

function Invoke-BuyMeACoffee {
    <#
    .SYNOPSIS
        Open BuyMeACoffe link

    .PARAMETER Button
    #>

    Start-Process "https://buymeacoffee.com/vukilis"
}

function Invoke-BuyMeAKofi {
    <#
    .SYNOPSIS
        Open BuyMeAKofi link

    .PARAMETER Button
    #>

    Start-Process "https://ko-fi.com/vukilis"
}

function Invoke-SponsorPayPal {
    <#
    .SYNOPSIS
        Open SponsorPayPal link

    .PARAMETER Button
    #>

    Start-Process "https://www.paypal.com/paypalme/vuklekic"
}

function Invoke-SponsorGithub {
    <#
    .SYNOPSIS
        Open SponsorGithub link

    .PARAMETER Button
    #>

    Start-Process "https://github.com/sponsors/vukilis"
}

$dragging = $false
$psform.Add_MouseLeftButtonDown({
    $dragging = $true
    $psform.DragMove()
})

$psform.Add_MouseLeftButtonUp({
    $dragging = $false
})

$psform.Add_MouseMove({
    if ($dragging) {
        $screenHeight = [Windows.SystemParameters]::PrimaryScreenHeight
        $mousePosition = [Windows.Forms.Cursor]::Position

        $maximizeThreshold = 24

        if ($mousePosition.Y -lt $maximizeThreshold) {
            $psform.WindowState = 'Maximized'
            $maxMargin = New-Object Windows.Thickness -ArgumentList 5, 5, 5, 5
            $wpf_MainGrid.Margin = $maxMargin
        } 
    }
})

function Maximize-Window {
    <#
    .SYNOPSIS
        Maximize application handler
    #>
    if ($psform.WindowState -eq 'Normal')
    {
        $psform.WindowState = 'Maximized'
        $maxMargin = New-Object Windows.Thickness -ArgumentList 5, 5, 5, 5
        $wpf_MainGrid.Margin = $maxMargin
    }
    else
    {
        $psform.WindowState = 'Normal'
        $maxMargin = New-Object Windows.Thickness -ArgumentList 0, 0, 0, 0
        $wpf_MainGrid.Margin = $maxMargin
    }
}
function Handle-DoubleLeftClick {
    Write-Host "Double Left Clicked!"
}
$doubleLeftClickEvent = [System.Windows.Input.MouseButtonEventHandler]{
    <#
    .SYNOPSIS
        Maximize application when double right click 
    #>
    param(
        [object]$sender,
        [System.Windows.Input.MouseButtonEventArgs]$e
    )

    if ($e.ChangedButton -eq [System.Windows.Input.MouseButton]::Left -and $e.ClickCount -eq 2) {
        Maximize-Window
        #Handle-DoubleLeftClick
    }
}
$wpf_ControlPanel.Add_MouseLeftButtonDown($doubleLeftClickEvent)
$wpf_DockerPanel.Add_MouseLeftButtonDown($doubleLeftClickEvent)

function Invoke-AboutButton {
    <#
    .SYNOPSIS
        Shows or hides the About page, following the state of the About button.

    .DESCRIPTION
        The page fades in over the content area and fades out again. When it has faded out it is
        collapsed, so it no longer catches clicks. Clicking the dimmed area around the page closes it.
    #>
    $wpf_CurrentScriptVersion.Content = $ScriptVersion

    $fade = New-Object Windows.Media.Animation.DoubleAnimation
    $fade.Duration = [Windows.Duration]::new([TimeSpan]::FromMilliseconds(160))
    if ($wpf_AboutButton.IsChecked) {
        $wpf_AboutGrid.Visibility = "Visible"
        $fade.To = 1
    } else {
        $fade.To = 0
        $fade.Add_Completed({
            # The button may have been checked again while the page faded out
            if (-not $wpf_AboutButton.IsChecked) { $wpf_AboutGrid.Visibility = "Collapsed" }
        })
    }
    $wpf_AboutGrid.BeginAnimation([Windows.UIElement]::OpacityProperty, $fade)
}

# A click on the dimmed area around the About page closes it (a click on the page itself does not)
$wpf_AboutGrid.Add_MouseLeftButtonDown({
    param($source, $e)
    if ($e.OriginalSource -eq $wpf_AboutGrid) {
        $wpf_AboutButton.IsChecked = $false
        Invoke-AboutButton
        $e.Handled = $true
    }
})


# Only the sidebar page buttons (Tab<N>BT) switch tabs. Other radio buttons, such as the package manager
# and shortcut icon choices, would otherwise make Invoke-Tabs deselect every tab and show a blank page.
$radioButtons = get-variable | Where-Object {$psitem.name -match '^wpf_Tab\d+BT$' -and $psitem.value -ne $null -and $psitem.value.GetType().name -eq "RadioButton"}
foreach ($radioButton in $radioButtons){
    $radioButton.value.Add_Click({
        [System.Object]$Sender = $args[0]
        Invoke-Tabs "wpf_$($Sender.name)"
    })
}

$buttons = get-variable | Where-Object {$psitem.name -like "wpf_*" -and $psitem.value -ne $null -and $psitem.value.GetType().name -eq "Button"}
foreach ($button in $buttons){
    $button.value.Add_Click({
        [System.Object]$Sender = $args[0]
        Invoke-Button "wpf_$($Sender.name)"
    })
}

$toggleButtons = get-variable | Where-Object {$psitem.name -like "wpf_*" -and $psitem.value -ne $null -and $psitem.value.GetType().name -eq "ToggleButton"}
foreach ($btn in $toggleButtons) {
    $btn.Value.Add_Click({
        $Sender = $args[0]
        Invoke-ToggleButtons -toggle "wpf_$($Sender.Name)" -isChecked ([bool]$Sender.IsChecked)
    })
}

$checkbox = get-variable | Where-Object {$psitem.name -like "wpf_*" -and $psitem.value -ne $null -and $psitem.value.GetType().name -eq "CheckBox"}
foreach ($box in $checkbox){
    $box.value.Add_Click({
        [System.Object]$Sender = $args[0]
        Invoke-Checkbox "wpf_$($Sender.name)"
    })
}

# Load all JSON configs automatically.
# Synchronized because the background runspace reads the same object (see Start-BackgroundTask).
$sync = [hashtable]::Synchronized(@{
    configs = @{
        tweaks = $tweaks
        preset = $tweakPresets
        appPreset = $appPreset
        feature = $feature
        configuration = $configuration
        applications = $applications
    }
    # Why Windows needs a restart, added by Request-Restart, also from a background task
    RestartReasons = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
})

# Headless (-Config or -Preset) mode is switched on in closure.ps1
$script:HeadlessMode = $false

# Background task state, used by the *BackgroundTask* helpers in functions/private/helper
$script:BackgroundTaskPool = $null
$script:BackgroundTaskPoolOpening = $null
$script:BackgroundTaskTimer = $null
$script:BackgroundTask = $null
$script:BackgroundTaskTickActive = $false
$script:TaskPanelHideAt = $null

# "Restart needed" notice in the status bar (Update-RestartNotice, Set-TaskStatusPanel, Invoke-RestartNoticeButton)
$script:RestartReasons = New-Object System.Collections.Generic.List[string]
$script:PendingRestartBaseline = @{}     # the pending restarts when the window opened (Initialize-RestartNotice)
$script:RestartNoticeDismissed = $false  # Later was pressed; a new reason shows the notice again
$script:RestartArmed = $false            # Restart was pressed once; the second press restarts Windows

# Theme state, used by Set-AppTheme and Initialize-AppTheme in functions/private/helper.
# Set here because StrictMode makes reading an unset variable an error, which SilentlyContinue then hides.
$script:AppTheme = "Dark"          # MainWindow.xaml opens with the dark palette
$script:DarkPalette = $null        # the dark brushes, kept by the first Set-AppTheme call
$script:ThemeLogos = @{}           # one logo image per theme, downloaded once
$script:AppThemeTimer = $null
$script:WindowsAppTheme = "Dark"   # the Windows app mode the timer last read (Initialize-AppTheme)
$script:AppThemeFollowsSystem = $true   # false once the App theme button in the title bar picks a theme

# Text size state, used by Set-FontScale and Initialize-FontScale in functions/private/helper
$script:FontScale = 1.0            # 1 = the design sizes in MainWindow.xaml (100 %)
$script:BaseFontSizes = $null      # the design value of each text size token, kept by the first Set-FontScale call

# Up time state, used by Update-UpTime and Initialize-UpTime in functions/public/info
$script:BootTime = $null           # when Windows last started, read in info.ps1
$script:UpTimeTimer = $null

# Latest release state, used by Initialize-LatestRelease and Update-LatestRelease in functions/private/helper
$script:GitHubRepository = "vukilis/Windows11-Optimizer-Debloater"
$script:LatestReleaseClient = $null    # the HttpClient that asks the GitHub API for the latest release
$script:LatestReleaseRequest = $null   # its running request (a .NET Task)
$script:LatestReleaseTimer = $null

# Search box state, used by Initialize-SearchFilter and Invoke-SearchFilter in functions/private/helper
$script:SearchFilters = @{}        # per search box name: the box, its icon and its Tag="SearchGroup" groups, read once at startup
$script:CollapsibleGroups = New-Object System.Collections.Generic.List[object]   # foldable groups (Initialize-CollapsibleGroups): header, body, arrow, search group, Collapsed

# App card state, used by Initialize-AppCards and Set-AppCardIcon in functions/private/installs
$script:PendingAppCards = New-Object System.Collections.Generic.List[object]   # app cards that wait for their icon and tooltip: card and its applications.json entry
$script:AppIconDownloads = [hashtable]::new()   # favicon downloads still running, keyed by their BitmapImage: card and app name
$script:UpgradesManager = "winget"   # the package manager of the Available upgrades list (Update-UpgradesView)
$script:AppxDisplayNames = @{}     # DEBLOAT: per AppX package name, the name the tab shows (Invoke-Debloat.ps1)
$script:RemovedAppx = @()            # DEBLOAT: the Get-RemovedAppx entries the Restore apps flyout shows
$script:AppxSearchConfig = [PSCustomObject]@{}   # DEBLOAT: per checkbox name, { Content = name shown }, so the search finds it

# STARTUP tab state, used by Invoke-StartupRefresh, Update-StartupList and Invoke-StartupToggle in functions/*/startup
$script:StartupLoaded = $false     # true once the list has been read (the tab loads it when first opened)
$script:StartupEntries = @()       # the entries from Get-StartupEntries; Enabled follows the switches

# Disk cleanup card (OPTIMIZATION tab), used by Update-DiskCleanupView and Invoke-DiskCleanupRun
$script:DiskCleanupSizes = @{}     # per item Id: its size in bytes when last measured

# Dropdown tweak state, used by Initialize-TweakComboBoxes and Invoke-TweakComboBox in functions/public/optimization
$script:TweakComboState = @{}      # per dropdown name: the index of the option last applied (-1 when none matched at startup)

# OPTIMIZATION presets, used by Invoke-TogglePreset and Invoke-OptimizationClear in functions/public/optimization.
# Each name is the preset switch name and its list in preset.json.
$script:PresetNames = @("fastPresetButton", "megaPresetButton", "ultraPresetButton", "laptopPresetButton")

# INSTALL presets, used by Invoke-ToggleAppPreset and Invoke-ClearProgramsButton in functions/public/installs.
# Each name is the preset switch name and its list of app ids in appPreset.json.
$script:AppPresetNames = @("litePresetButton", "devPresetButton", "gamingPresetButton")

function Invoke-ToggleButtons {
    Param ([string]$ToggleButton, [bool]$isChecked)

    switch -Wildcard ($ToggleButton) {
        "wpf_AboutButton"    { Invoke-AboutButton }
        "wpf_FontSizeButton" { }   # opens FontSizePopup through its IsOpen binding (Initialize-FontScale)
        "wpf_AppThemeButton" { Invoke-AppThemeButton -IsChecked $isChecked }   # this window only, not Windows
        "wpf_SettingsButton" { Invoke-SettingsButton }
        "wpf_fastPresetButton"  { Invoke-TogglePreset -Name "fastPresetButton" }
        "wpf_megaPresetButton"  { Invoke-TogglePreset -Name "megaPresetButton" }
        "wpf_ultraPresetButton" { Invoke-TogglePreset -Name "ultraPresetButton" }
        "wpf_laptopPresetButton" { Invoke-TogglePreset -Name "laptopPresetButton" }
        "wpf_litePresetButton"   { Invoke-ToggleAppPreset -Name "litePresetButton" }
        "wpf_devPresetButton"    { Invoke-ToggleAppPreset -Name "devPresetButton" }
        "wpf_gamingPresetButton" { Invoke-ToggleAppPreset -Name "gamingPresetButton" }
        "wpf_CategoryFilter*" { }

        default {
            $toggleName = $ToggleButton -replace '^wpf_', ''
            $toggleEntry = $null

            if ($sync.configs.tweaks.PSObject.Properties.Name -contains $toggleName) {
                $toggleEntry = $sync.configs.tweaks.$toggleName
            }

            if (-not $toggleEntry) {
                Write-Warning "No toggle matched for '$toggleName'"
                return
            }

            $messageName = if ($isChecked) { "EnableMessage" } else { "DisableMessage" }
            $action = if ($toggleEntry.PSObject.Properties.Name -contains $messageName) { "$($toggleEntry.$messageName)" } else { "$($toggleEntry.Content)" }

            # Registry, scripts, services and firewall changes run in the background runspace
            $started = Start-BackgroundTask -Name $action -ArgumentList @{ ToggleName = $toggleName; IsChecked = $isChecked; Action = $action } -ScriptBlock {
                param($ToggleName, $IsChecked, $Action)

                $toggleEntry = $sync.configs.tweaks.$toggleName

                # Save the values this switch is about to change, for Restore
                Save-TweakSnapshot -TweakNames @($ToggleName) -Action $Action | Out-Null

                Write-Host "$action" -ForegroundColor Green

                foreach ($regEntry in $toggleEntry.registry) {
                    $value = if ($isChecked) { $regEntry.Value } else { $regEntry.OriginalValue }
                    try { Set-RegistryValue -Path $regEntry.Path -Name $regEntry.Name -Type $regEntry.Type -Value $value } catch {
                        Write-Warning "Failed to set registry value at $($regEntry.Path)\$($regEntry.Name): $_"
                    }
                }

                $scriptType = if ($isChecked) { "InvokeScript" } else { "UndoScript" }
                if ($toggleEntry.PSObject.Properties.Name -contains $scriptType) {
                    foreach ($script in $toggleEntry.$scriptType) {
                        try {
                            Write-Host "Running $scriptType for '$toggleName'" -ForegroundColor Cyan
                            # Invoke-Expression $script
                            Invoke-Scripts -Name $toggleEntry.Content -Script $script
                        } catch {
                            Write-Warning "Failed to run $scriptType for '$toggleName': $_"
                        }
                    }
                }

                if ($toggleEntry.PSObject.Properties.Name -contains 'service') {
                    foreach ($svc in $toggleEntry.service) {
                        try {
                            $service = Get-Service -Name $svc.Name -ErrorAction Stop
                            $desiredType = if ($isChecked) { $svc.StartupType } else { $svc.OriginalType }

                            Write-Host "Setting service $($svc.Name) startup type to $desiredType" -ForegroundColor Yellow
                            Set-WinService -Name $svc.Name -StartupType $desiredType
                        }
                        catch {
                            Write-Warning "Service $($svc.Name) not found or could not be modified: $_"
                        }
                    }
                }

                if ($toggleEntry.PSObject.Properties.Name -contains 'firewall') {
                    foreach ($fw in $toggleEntry.firewall) {
                        try {
                            $desiredAction = if ($isChecked) { $fw.Action } else { 
                                if ($fw.Action -eq "Disable") { "Enable" } else { "Disable" }
                            }
                            Write-Host "Setting firewall group '$($fw.Group)' on profile '$($fw.Profile)' to $desiredAction" -ForegroundColor Cyan
                            Set-FirewallRule -Group $fw.Group -Profile $fw.Profile -Action $desiredAction
                        }
                        catch {
                            Write-Warning "Failed to modify firewall rule group '$($fw.Group)': $_"
                        }
                    }
                }

                # A switch with "RequiresRestart": true shows the "Restart needed" notice
                Request-Restart -TweakNames @($ToggleName)
            }

            if (-not $started) {
                # Another task is still running: flip the toggle back so it keeps matching the system
                $toggle = Get-Variable -Name $ToggleButton -ValueOnly -ErrorAction Ignore
                if ($toggle) { $toggle.IsChecked = -not $isChecked }
            }
        }
    }
}

# Handlers that only change the system are wrapped in Start-BackgroundTask here.
# Handlers that read controls (install, debloat, optimization, features, ...) read them first and
# then start their own background task, see e.g. Invoke-installButton.
$script:ButtonActions = @{
    'wpf_CloseButton'      = { Invoke-CloseButton }
    'wpf_MinButton'        = { Invoke-MinButton }
    'wpf_MaxButton'        = { Invoke-MaxButton }
    'wpf_buymeacoffee'     = { Invoke-BuyMeACoffee }
    'wpf_buymeakofi'       = { Invoke-BuyMeAKofi }
    'wpf_sponsorpaypall'   = { Invoke-SponsorPayPal }
    'wpf_sponsorgithub'    = { Invoke-SponsorGithub }
    'wpf_SelectDebloat'    = { Invoke-SelectApplication }
    'wpf_SelectDebloatAll' = { Invoke-SelectApplicationAll }
    'wpf_UnselectDebloatAll' = { Invoke-UnselectApplicationAll }
    'wpf_UninstallDebloat' = { Invoke-UninstallDebloat }
    'wpf_RestoreDebloat'   = { Invoke-RestoreDebloat }        # finds the removed apps, then opens the Restore apps flyout
    'wpf_AppxRestoreRun'   = { Invoke-RestoreDebloatRun }
    'wpf_AppxRestoreClose' = { $wpf_AppxRestorePopup.IsOpen = $false }
    'wpf_StartupRefresh'   = { Invoke-StartupRefresh }
    'wpf_CopySystemInfo'   = { Invoke-CopySystemInfo }
    'wpf_BatteryReport'    = { Invoke-BatteryReport }
    'wpf_EnergyReport'     = { Invoke-EnergyReport }
    'wpf_ReliabilityRefresh' = { Invoke-ReliabilityHistory }
    'wpf_ReliabilityMonitor' = { Invoke-ReliabilityMonitor }
    'wpf_BootHistoryRefresh' = { Invoke-BootHistory }
    'wpf_ReliabilityHide'    = { Switch-CardList -List $wpf_ReliabilityList -Button $wpf_ReliabilityHide }
    'wpf_BootHistoryHide'    = { Switch-CardList -List $wpf_BootHistoryList -Button $wpf_BootHistoryHide }
    'wpf_optimizationButton' = { Invoke-optimizationButton }
    'wpf_optimizationUndoButton' = { Invoke-OptimizationUndo }
    'wpf_optimizationClearButton' = { Invoke-OptimizationClear }
    'wpf_GetInstalledTweaks' = { Invoke-GetInstalledTweaks }
    'wpf_TweakHistoryButton' = { Invoke-TweakHistoryButton }     # opens the Restore flyout
    'wpf_TweakHistoryRestore' = { Invoke-TweakSnapshotRestore }
    'wpf_TweakHistoryFolder' = { Invoke-TweakHistoryFolder }
    'wpf_TweakPreviewButton' = { Invoke-TweakPreviewButton }     # opens the Preview flyout
    'wpf_CleanupMeasure' = { Invoke-DiskCleanupMeasure }
    'wpf_CleanupRun' = { Invoke-DiskCleanupRun }
    'wpf_TweakPreviewClose' = { $wpf_TweakPreviewPopup.IsOpen = $false }
    'wpf_TweakPreviewRun' = { $wpf_TweakPreviewPopup.IsOpen = $false; Invoke-OptimizationButton }
    'wpf_ImportButton' = { Invoke-ImportConfig }
    'wpf_ExportButton' = { Invoke-ExportConfig }
    'wpf_ApplyDNS' = {
        if (-not $wpf_ddlDNS.SelectedItem) {
            Write-Warning "Select a DNS provider first."
            return
        }
        $provider = [string]$wpf_ddlDNS.SelectedItem.Content
        Start-BackgroundTask -Name "Apply DNS: $provider" -ArgumentList @{ Provider = $provider } -ScriptBlock {
            param($Provider)
            Invoke-ApplyDNS -Provider $Provider
        }
    }
    'wpf_DnsBenchmark'     = { Invoke-DnsBenchmark }
    'wpf_Updatesdefault'   = { Start-BackgroundTask -Name "Set updates to default" -ScriptBlock { Invoke-UpdatesDefault } }
    'wpf_PauseUpdate'      = { Start-BackgroundTask -Name "Pause Windows Update" -ScriptBlock { Invoke-PauseUpdate } }
    'wpf_FixesUpdate'      = { Start-BackgroundTask -Name "Reset Windows Update" -ScriptBlock { Invoke-FixesUpdate } }
    'wpf_Updatesdisable'   = { Start-BackgroundTask -Name "Disable Windows Update" -ScriptBlock { Invoke-UpdatesDisable } }
    'wpf_Updatessecurity'  = { Start-BackgroundTask -Name "Set security updates only" -ScriptBlock { Invoke-UpdatesSecurity } }
    'wpf_PanelControl'     = { Invoke-Configs -Panel $button }
    'wpf_PanelPnF'         = { Invoke-Configs -Panel $button }
    'wpf_PanelNetwork'     = { Invoke-Configs -Panel $button }
    'wpf_PanelPower'       = { Invoke-Configs -Panel $button }
    'wpf_PanelSound'       = { Invoke-Configs -Panel $button }
    'wpf_PanelSystem'      = { Invoke-Configs -Panel $button }
    'wpf_PanelUser'        = { Invoke-Configs -Panel $button }
    'wpf_PanelServices'    = { Invoke-Configs -Panel $button }
    'wpf_PanelWindowsFirewall' = { Invoke-Configs -Panel $button }
    'wpf_PanelTimedate'    = { Invoke-Configs -Panel $button }
    'wpf_PanelDeviceManager' = { Invoke-Configs -Panel $button }
    'wpf_PanelExplorerOption' = { Invoke-Configs -Panel $button }
    'wpf_PanelRegedit'     = { Invoke-Configs -Panel $button }
    'wpf_PanelScheduler'   = { Invoke-Configs -Panel $button }
    'wpf_PanelResourceMonitor' = { Invoke-Configs -Panel $button }
    'wpf_PanelSysConf'     = { Invoke-Configs -Panel $button }
    'wpf_PanelEvent'       = { Invoke-Configs -Panel $button }
    'wpf_PanelSysInfo'     = { Invoke-Configs -Panel $button }
    'wpf_PanelDiskManagement' = { Invoke-Configs -Panel $button }
    'wpf_PanelComputer'    = { Invoke-Configs -Panel $button }
    'wpf_PanelAutologin'   = { Start-BackgroundTask -Name "Autologon" -ScriptBlock { Invoke-PanelAutologin } }
    'wpf_PanelRegion'      = { Invoke-Configs -Panel $button }
    'wpf_DblInstall'       = { Invoke-installButton }
    'wpf_DblGetInstalled'  = { Invoke-getInstallButton }
    'wpf_DblUninstall'     = { Invoke-UninstallButton }
    'wpf_DblClearPrograms' = { Invoke-ClearProgramsButton }
    'wpf_CheckUpgrades'    = { Invoke-CheckUpgrades }
    'wpf_UpgradesRunSelected' = { Invoke-UpgradeAvailable }
    'wpf_UpgradesRunAll'   = { Invoke-UpgradeAvailable -All }
    'wpf_UpgradesHide'     = { $wpf_UpgradesPanel.Visibility = "Collapsed" }
    'wpf_DblChocoInstall'  = { Start-BackgroundTask -Name "Install Chocolatey" -ScriptBlock { Invoke-ChocoInstall } }
    'wpf_DblChocoUpgrade'  = { Start-BackgroundTask -Name "Upgrade Chocolatey" -ScriptBlock { Invoke-ChocoUpgrade } }
    'wpf_DblChocoUninstall' = { Start-BackgroundTask -Name "Uninstall Chocolatey" -ScriptBlock { Invoke-ChocoUninstall } }
    'wpf_DblWingetFix'     = { Start-BackgroundTask -Name "Install winget" -ScriptBlock { Invoke-FixesWinget } }
    'wpf_DblMsStoreFix'    = { Start-BackgroundTask -Name "Repair Microsoft Store" -ScriptBlock { Invoke-MsStoreFix } }
    'wpf_ShortcutApp'      = {
        $iconType = "Light"
        if ($wpf_ShortcutAppDarkIcon.IsChecked -eq $true) { $iconType = "Dark" }
        Invoke-ShortcutApp -ShortcutToAdd "Win11Deb" -IconType $iconType
    }
    'wpf_FixesNetwork'     = { Start-BackgroundTask -Name "Reset network" -ScriptBlock { Invoke-FixesNetwork } }
    'wpf_FixesSound'       = { Start-BackgroundTask -Name "Restart audio service" -ScriptBlock { Invoke-FixesSound } }
    'wpf_RegistryBackup'   = { Invoke-RegistryBackup }
    'wpf_RepairWindows'    = {
        $checkDisk = $wpf_RepairWindowsChkdsk.IsChecked -eq $true
        Start-BackgroundTask -Name "Repair Windows" -ArgumentList @{ CheckDisk = $checkDisk } -ScriptBlock {
            param($CheckDisk)
            Invoke-RepairWindows -CheckDisk:$CheckDisk
        }
    }
    'wpf_VsCodeMenu'       = { Start-BackgroundTask -Name "Add VS Code context menu" -ScriptBlock { Invoke-VsCodeMenu } }
    'wpf_VsCodeMenuRemove' = { Start-BackgroundTask -Name "Remove VS Code context menu" -ScriptBlock { Invoke-VsCodeMenuRemove } }
    'wpf_WingetConfig'     = { Set-WingetConfig }
    'wpf_FixesADB'         = { Invoke-FixADB }
    'wpf_ActivateWindows'  = { Invoke-ActivateWindows }
    'wpf_TaskCancelButton' = { Stop-BackgroundTask }
    'wpf_TaskRestartButton'      = { Invoke-RestartNoticeButton -Action Restart }
    'wpf_TaskRestartLaterButton' = { Invoke-RestartNoticeButton -Action Later }
    'wpf_FontSizeReset'    = { $wpf_FontSizeSlider.Value = 100 }   # the slider's ValueChanged applies it (Initialize-FontScale)
}

function Invoke-Button {

    <#
    
        .DESCRIPTION
        Meant to make creating buttons easier. There is a section below in the gui that will assign this function to every button.
        This way you can dictate what each button does from this function. 
    
        Input will be the name of the button that is clicked. 
    #>
    
    Param ([string]$Button) 

    if ($Button -match '^wpf_Tab\d+BT$') {
        Invoke-Tabs $Button
        return
    }

    if ($script:ButtonActions.ContainsKey($Button)) {
        & $script:ButtonActions[$Button]
    } else {
        Write-Warning "No action matched for button '$Button'"
    }
}

$script:CheckboxActions = @{
    'wpf_ToggleXboxPreset'  = { Invoke-ToggleXboxPreseta }
    'wpf_ToggleRecommendedPreset' = { Invoke-ToggleRecommendedPreset }
}

function Invoke-Checkbox {
    <#
    
        .DESCRIPTION
        Meant to make creating checkboxes easier. There is a section below in the gui that will assign this function to every button.
        This way you can dictate what each checkbox does from this function. 
    
        Input will be the name of the checkbox that is clicked. 
    #>

    Param ([string]$checkbox) 

    if ($script:CheckboxActions.ContainsKey($checkbox)) {
        & $script:CheckboxActions[$checkbox]
    }
}
################################
####  Navigation Controls  #####
################################
function Invoke-Tabs {

    <#
    
        .DESCRIPTION
        Sole purpose of this fuction reduce duplicated code for switching between tabs. 
    
    #>

    Param ($ClickedTab)
    $Tabs = Get-Variable wpf_Tab?BT
    $TabNav = Get-Variable wpf_TabNav
    $x = [int]($ClickedTab -replace "wpf_Tab","" -replace "BT","") - 1

    0..($Tabs.Count -1 ) | ForEach-Object {
        
        if ($x -eq $psitem){
            $TabNav.value.Items[$psitem].IsSelected = $true
        }
        else{
            $TabNav.value.Items[$psitem].IsSelected = $false
        }
    }
}
Invoke-Tabs "wpf_Tab1BT"

Function Get-Author7 {
    <#
        .SYNOPSIS
        This function will show basic information about author and app
        This is for powershell v7.1+
    #>
    
    Clear-Host
    $colors = @("`e[38;5;200m", "`e[38;5;51m", "`e[38;5;98m")

    function Get-RandomColor {
        Get-Random -InputObject $colors
    }

    $text = @"
           __      __          _      __   _   _       
           \ \    / /         | |    /_ | | | (_)      
            \ \  / /   _   _  | | __  | | | |  _   ___ 
             \ \/ /   | | | | | |/ /  | | | | | | / __|
              \  /    | |_| | |   <   | | | | | | \__ \
               \/      \__,_| |_|\_\  |_| |_| |_| |___/
        
GitHub:                                 Website:
https://github.com/vukilis              https://vukilis.com

Name:                                   Version:
Windows11 Optimizer&Debloater           $ScriptVersion  
"@
    $coloredText = $text.ToCharArray() | ForEach-Object {
        $randomColor = Get-RandomColor
        "$randomColor$_`e[0m"
    }
    Write-Output ($coloredText -join "")
    Write-Host "`n"
}

Function Get-Author5 {
    <#
        .SYNOPSIS
        This function will show basic information about author and app
        This is for powershell v5.1
    #>

    Clear-Host
    $colors = @("Red", "Cyan", "Magenta")

    function Get-RandomColor {
        Get-Random -InputObject $colors
    }

    $text = @"
           __      __          _      __   _   _       
           \ \    / /         | |    /_ | | | (_)      
            \ \  / /   _   _  | | __  | | | |  _   ___ 
             \ \/ /   | | | | | |/ /  | | | | | | / __|
              \  /    | |_| | |   <   | | | | | | \__ \
               \/      \__,_| |_|\_\  |_| |_| |_| |___/
        
GitHub:                                 Website:
https://github.com/vukilis              https://vukilis.com

Name:                                   Version:
Windows11 Optimizer&Debloater           $ScriptVersion    
"@

    $coloredText = $text.ToCharArray() | ForEach-Object {
        $randomColor = Get-RandomColor
        Write-Host $_ -ForegroundColor $randomColor -NoNewline
    }

    Write-Host "`n"
}


function Art {
    <#
        .SYNOPSIS
        This function will show tweak message in console in different colors
    #>

    param (
        [string]$artN,
        [string]$ch = "White"
    )

    $artN | ForEach-Object {
        Write-Host $_ -NoNewline -ForegroundColor $ch
    }

    Write-Host "`n"
}

### Get all variables from form
# Get-Variable wpf_*
# Function to download a file

$downloadUrl = "https://raw.githubusercontent.com/vukilis/Windows11-Optimizer-Debloater/$branch/logo-light.png"
$destinationPath = Join-Path $env:TEMP "win11deb-logo.png"

# Check if the file already exists
if (-not (Test-Path $destinationPath)) {
    # File does not exist, download it
    $wc = New-Object System.Net.WebClient
    $wc.DownloadFile($downloadUrl, $destinationPath)
    Write-Host "File downloaded to: $destinationPath"
} else {
    Write-Output "File already exists at: $destinationPath"
}

