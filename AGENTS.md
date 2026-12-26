# AGENTS.md

Guidance for AI coding agents working in this repository.

## What this is

Windows 11 Optimizer & Debloater: a PowerShell + WPF GUI tool, run as administrator, that shows system info, installs apps (winget/choco), removes AppX bloat, applies registry/service/scheduled-task tweaks, manages Windows Update, and opens legacy config panels. Users run it with `iwr -useb vukilis.com/win11deb | iex`. That command runs the compiled single-file script `win11deb.ps1`.

## The one rule that matters most

**`win11deb.ps1` is generated. Never edit it by hand.** Edit the sources (`scripts/`, `functions/`, `config/`, `xaml/`), then rebuild with `compile.ps1`. The compiled file is committed, so every commit that changes sources must also include the regenerated `win11deb.ps1`. Git history follows this convention.

`MainWindow.xaml` is **not** embedded in `win11deb.ps1`. At runtime it is loaded from the local `xaml/` folder, or downloaded from GitHub when the script runs from memory.

## Commands

Run all commands from the repo root. `compile.ps1` and the tests use relative paths. Inside Git Bash, use forward slashes (`./compile.ps1`), because backslashes are stripped.

```powershell
pwsh -NoProfile -File ./compile.ps1                         # build win11deb.ps1 (validates JSON first; on any error exits 1 and keeps the old file)
pwsh -NoProfile -File ./win11deb.ps1 -SmokeTest             # validate embedded configs and exit, no GUI, no elevation
pwsh -NoProfile -c "Invoke-Pester -Path ./tests/Core.Tests.ps1"   # Pester 5 (CONTRIBUTING's `-Script` is Pester 4 syntax)
```

Verify a change with: compile → smoke test → Pester. There is no linter and no CI.

**Do not launch the GUI or run `-Config` or `-Preset`.** `win11deb.ps1` (without `-SmokeTest`) needs administrator rights and applies real changes to the machine: registry, services, AppX removal, Windows Update. Headless `-Config <file.json>` and `-Preset Fast|Mega|Ultra|Laptop` also apply real changes. If you need to see a change working, ask the user to run it.

## Task list

`TODO.md` holds the planned features. Use it as the task list:

- When the user asks you to work on "the next task" or a task by number, take it from `TODO.md`. Without a number, take the first open task (`[ ]`) of the highest priority group.
- When you start a task, mark it `[~]`. When it is done and verified (compile, smoke test, Pester), remove it from its group and sum it up in a few words in the "Shipped" section at the top: one bullet per release, as in `- **Release 2026.12.20** (tasks 2, 9): Repair Windows (DISM + SFC), health check.` If the release already has a bullet, add the task to it. Also add the change to `CHANGELOG.md`.
- If a task turns out to need a different approach than `TODO.md` describes, update its description in the same change.
- When the user asks for a new feature that is not in the list and you cannot do it now, or you find one worth doing, add it to `TODO.md` in the matching priority group. Do not start tasks under "Not planned" without asking the user.
- Keep `TODO.md` ASCII-only and in English, like the rest of the docs.

## Layout

```
compile.ps1            build script -> win11deb.ps1
win11deb.ps1           GENERATED artifact (committed)
scripts/start.ps1      administrator check, transcript log, $ScriptVersion
scripts/main.ps1       XAML load, wpf_* variable binding, event routing, INSTALL tab generation
scripts/closure.ps1    PS version banner, -Config/-Preset headless path, ShowDialog()
functions/private/     internal helpers (helper, installs, debloat, startup, optimization, config)
functions/public/      UI handlers (info, installs, debloat, startup, optimization, updates, config)
config/*.json          data-driven definitions (tweaks, presets, features, config buttons, apps, appx)
config/icons/          app icons for the INSTALL tab, <app id>.png, 48x48, added by hand, embedded by compile.ps1
THIRD-PARTY-NOTICES.md licence notice for bundled icons from another project (keep it)
TODO.md                planned features: the task list (see "Task list" below)
xaml/MainWindow.xaml   entire UI (~2600 lines)
tests/Core.Tests.ps1   Pester JSON validation tests
speed-test.ps1         measures GUI startup time (dev utility, not compiled)
cursor.zip, edgeremoval.bat, *.ico, logo*.png   runtime assets, downloaded from GitHub raw URLs
```

`CONTRIBUTING.md` mentions `functions/public/services/`, but that folder does not exist.

## How the build concatenates (order matters)

`compile.ps1` writes, in this order:

1. The script header, with the `param([switch]$SmokeTest, [string]$Config, [string]$Preset)` block, `#requires -Version 5.1`, `Set-StrictMode -Version Latest`, and checks that stop the script (with `return`, not `exit`) when `-Preset` is not Fast, Mega, Ultra or Laptop, or when both `-Config` and `-Preset` are given.
   - Put no validation attribute (`[ValidateSet()]`, `[ValidateNotNullOrEmpty()]`, ...) on these parameters. Under `iwr | iex` the `param()` block runs as plain variable declarations, so the attribute checks the empty value and the script stops with "The attribute cannot be added because variable ... would no longer be valid". Check the value in code instead.
2. The embedded JSON:
   - `$programs` and `$appx` are arrays of JSON **strings**, so each item needs `| ConvertFrom-Json`.
   - `$tweaks`, `$tweakPresets`, `$appPreset`, `$feature`, `$configuration` and `$applications` are parsed objects held in `@' ... '@` here-strings. Each is named after its file, except `preset.json`: PowerShell names ignore case, so `$preset` would be the `-Preset` parameter. Do not add a script-level variable named after a parameter.
   - `$appIcons` is a parsed object too: one property per file in `config/icons`, named after the app id, holding the PNG as base64.
3. The `-SmokeTest` early exit.
4. `scripts/start.ps1`, then `scripts/main.ps1`.
5. The function folders, in this order: `private/helper` → `public/info` → `private|public/installs` → `debloat` → `startup` → `optimization` → `public/updates` → `private|public/config`. Files within each folder are in alphabetical order.
6. `scripts/closure.ps1`. This must come last, because it calls `ShowDialog()`.

Some function files run top-level code as soon as they are loaded, not just define functions:

- `Set-AddWPFForm.ps1` generates the feature checkboxes.
- `Get-ToggleStatus.ps1` calls itself.

If you add top-level code, it runs at that point in the order, before the window is shown. When you add a new folder under `functions/`, you must also add it to `compile.ps1`. The build does not glob recursively from the root.

The output is written with `-Encoding ascii`, so **any non-ASCII character turns into `?`** in `win11deb.ps1`. Keep new source and JSON content ASCII-only.

## Runtime architecture

- **Control binding:** every XAML element with `Name="X"` becomes the variable `$wpf_X` (see `main.ps1`).
- **Event routing** (in `main.ps1`):
  - **Button:** `Invoke-Button` looks up `$script:ButtonActions['wpf_<Name>']`. A button with no entry only logs a warning. Buttons named `wpf_Tab<N>BT` go to `Invoke-Tabs`.
  - **ToggleButton:** `Invoke-ToggleButtons` handles a few special cases (About, the OPTIMIZATION and INSTALL presets). Every other ToggleButton falls through to a lookup of `tweaks.json[<Name>]`. On checked it applies `registry[].Value`, `InvokeScript`, `service[].StartupType` and `firewall[]`. On unchecked it applies `OriginalValue`, `UndoScript`, `OriginalType` and the inverted firewall action.
  - **CheckBox:** `Invoke-Checkbox` only routes the debloat Xbox preset checkbox in `$script:CheckboxActions`. Tweak checkboxes do nothing on click. `Invoke-OptimizationButton` reads them later by name (`Get-Variable wpf_<key>`).
  - **ComboBox (dropdown tweak):** not routed in `main.ps1`. `Initialize-TweakComboBoxes` (called from `closure.ps1`) fills every `Type: "ComboBox"` tweak, selects the option that matches the registry (`Get-TweakComboSelection`), and connects `SelectionChanged` to `Invoke-TweakComboBox`, which applies the picked option in a background task. Run Tweaks, Undo, Clear and Detect applied skip dropdown tweaks, as they skip toggles.
  - **Shared code for switches and dropdowns:** `Set-TweakToggle` and `Set-TweakDropdown` apply one, without controls and without a snapshot (the caller saves it). `Get-TweakToggleState` and `Get-TweakComboSelection` read one. `Update-TweakSwitches` shows the state of the system in all of them; it runs after a switch, Run tweaks, Undo, Restore, Import, and after the DEBLOAT tab removed or restored apps. A switch with `AppxPackage` (a package name) is off while the user does not have that app (`Test-AppxInstalled`), and turning it on then only warns, with the text of `AppxHint`. A switch reacts to `Click` only, so setting `IsChecked` in code applies nothing; a dropdown needs its `$script:TweakComboState` set before its `SelectedIndex`.
- **Shared state:** `$sync.configs.{tweaks,preset,appPreset,feature,configuration,applications}`, `$script:DynamicAppCheckBoxes`, `$global:FeatureControls`, and `$script:HeadlessMode` (set by `-Config` and `-Preset`; tasks then run inline and `Show-TaskStatusNotice` shows nothing).
- **Headless mode:** `closure.ps1` runs `-Config <file.json>` (`Invoke-ApplyConfigFile`) or `-Preset Fast|Mega|Ultra|Laptop` (`Invoke-ApplyPreset`) and returns before the window is shown.
  - Both build a config object of the exported-file shape (`dns`, `tweaks`, `toggles`, `dropdowns`, `updates`, `features`, `debloatedApps`, `packageManager`, `installApps`, all optional) and pass it to `Invoke-ApplyConfig -Config <object> -Source <text>`, which saves the tweak snapshot, records the restart reasons and applies it. `Invoke-ApplyPreset` sets `tweaks` to the preset's list in `preset.json` (`<name>PresetButton`), in its order.
  - `Invoke-ApplyConfig` works in this order: snapshot, `updates.mode`, DNS, switches and dropdowns, tweaks, features, debloat, installs, `updates.mode` when it is `disable` (features and apps can need the update services), summary, Restart Computer. The switches come before the tweaks because some set the same values (`DblTelemetry` and `ComboTelemetryLevel`), and a ticked tweak must win over the state exported with it.
  - `Get-TweakRunOrder` puts tweak names in `tweaks.json` order with `DblRestartPC` last. Keep that entry the last one in `tweaks.json` too, because Run tweaks follows the file (a Pester test checks it). It restarts through `Invoke-RestartWindows` (`shutdown.exe /r /t 0`, never forced).
  - `toggles` (name -> true or false) and `dropdowns` (name -> option) come from `Get-TweakSwitchStates` on export, read from the system. `Get-TweakSwitchChanges` lists the ones that differ and warns about unknown ones, and `Invoke-TweakSwitchChanges` applies them. Import (`Invoke-ImportConfig`) uses the same two in one background task; it only selects the rest.
  - `updates.mode` is `disable`, `pause`, `security`, `default` or `fixes`. The export writes `Get-UpdateMode` (from the registry), except `default`. It can also return `pauseExpired`, a state to repair and not a mode: the export leaves it out and names the button to press, and `Invoke-UpdateMode` does not accept it. `Invoke-UpdateMode` runs the matching handler. Import only names the button to press, because those buttons act at once.
- **Administrator rights:** without them, `start.ps1` prints how to open an administrator terminal and stops, before the log, the window and the headless mode. It never asks for the rights itself, on purpose: do not add a UAC prompt or a restart as administrator.
  - It stops with `return`. Never use `exit` there: in a run from memory it closes the user's console.
- **Background tasks:** slow work runs in a background runspace so the window stays responsive. `Start-BackgroundTask -Name -ScriptBlock [-ArgumentList] [-OnComplete] [-State]` starts it. The helpers are the `*BackgroundTask*` and `*Task*` files in `functions/private/helper/`.
  - `closure.ps1` calls `Initialize-BackgroundTasks` before `ShowDialog()` and `Close-BackgroundTasks` after it.
  - The pool has one STA thread, so only one task runs at a time. Starting a second task writes a "still running" line to the console and returns `$false`.
  - The worker gets every function this run defines, plus `$sync`, `$programs`, `$appx`, `$branch` and `$ScriptVersion`. It does **not** get WPF controls.
  - `$script:BaselineFunctions` (top of `main.ps1`) holds the functions that existed before the run, with their script blocks. A function the run defines again gets a new script block, so it is still copied. This matters when an earlier `iwr ... | iex` run in the same console left its functions in the global scope.
  - A `DispatcherTimer` (`Update-BackgroundTaskStatus`) drives the status bar at the bottom of the window: `TaskStatusPanel`, `TaskStatusText`, `TaskProgressBar` and `TaskCancelButton` in the XAML.
  - When the task ends, `Complete-BackgroundTask` reports the outcome in the status bar and the console, and runs `OnComplete` on the UI thread.
  - `Write-TaskWarning "..."` is for something the task skipped or could not do and the user must know. It warns in the console and adds the text to the task's `Notices`, which the status bar shows for 30 seconds when the task has ended. An `OnComplete` that writes its own status line must show `$Task.Notices` too (`Show-TaskResults -Notices`).
  - In headless mode (`-Config`, `-Preset`), and when called from inside a task, `Start-BackgroundTask` runs the script block inline.
- **`$branch`** (top of `scripts/main.ps1`) selects which GitHub branch the XAML, logo and icons are downloaded from. It is `"dev"` on `dev` and `"main"` on `main`. Two places hardcode the branch instead: `Invoke-ShortcutApp.ps1` and the cursor tweak scripts in `tweaks.json` (`raw/dev/cursor.zip`).
- **Theme:** the window follows the Windows app mode (`AppsUseLightTheme` under `HKCU:\...\Themes\Personalize`) until the user picks a theme for the app. There are two separate switches:
  - `AppThemeButton` in the title bar changes only this window (`Invoke-AppThemeButton`): it writes nothing to the registry, and from then on, until the window closes, the window keeps that theme (`$script:AppThemeFollowsSystem = $false`). `Update-AppThemeButton` sets its state (checked is dark, moon; unchecked is light, sun) and tooltip.
  - `ToggleDarkMode` is a normal `Toggle` tweak in the Appearance section of the OPTIMIZATION tab. It changes the Windows theme (apps and system) and restarts Explorer.
  - `MainWindow.xaml` holds both palettes: the top-level brushes are the dark palette and the default look, and the `LightPalette` dictionary holds the light brushes under the same keys.
  - `Initialize-AppTheme` (called from `closure.ps1`) applies the current mode and checks it every 2 seconds. On a change it sets `ToggleDarkMode` to match and, while the app still follows Windows, switches the window's theme too.
  - `Set-AppTheme` swaps the brushes and the logos: `logo-light.png` (gold) in dark mode, `logo.png` (blue) in light mode.
- **Text size:** the `FontSizeButton` in the title bar opens the `FontSizePopup` flyout, whose slider sets the text size from 80 to 150 %.
  - `MainWindow.xaml` keeps every text size in a `sys:Double` token (`FontSizeCaption`, `FontSizeBody`, ..., `LineHeightBody`).
  - `Set-FontScale` sets every resource whose name starts with `FontSize` or `LineHeight` to its design value times the scale. `Initialize-FontScale` (called from `closure.ps1`) connects the slider, the percent label and the Reset button.
  - The flyout's own text has fixed sizes, so the slider does not move under the mouse while the window resizes its text.
- **Search boxes:** both tabs use the same code. `CheckboxFilter` filters the INSTALL apps under `AppCatalog`, and `TweakFilter` filters the OPTIMIZATION tweaks under `TweaksList`.
  - `Initialize-SearchFilter` (called from `closure.ps1`, after the app checkboxes exist) reads each box's groups once into `$script:SearchFilters`. A group is an element with `Tag="SearchGroup"`: an app category, a card of tweaks or a section of switches.
  - In a group, the first `TextBlock` is the title. A `CheckBox` is a row, and so is a `Border` that holds a plain `ToggleButton` (a switch row), a dropdown, or a `DockPanel` with a `CheckBox` and a value (a Disk cleanup row, matched on the checkbox label only).
  - `Invoke-SearchFilter` runs on every keystroke. A row matches on its label, and on the tweaks its `tweaks.json` `Content` too. A group hides when no row matches, and shows whole when its title matches.
  - On the INSTALL tab, the search hides the group, while the category buttons and the header arrows hide the header and grid inside it. Keep those three on different elements, so they do not undo each other.
  - Space groups with a bottom margin, not a top margin, so a hidden first group leaves no gap.
  - `Set-SearchIcon` switches a box between the search glyph and the reset X.
- **Command bar (OPTIMIZATION tab):** the presets are tiles (`PresetTileStyle`: `Tag` is the icon, `Background` the preset's colour) in the `PresetTiles` grid, above the action buttons.
  - `Initialize-ResponsiveLayout` shows the tiles in 4, 2 or 1 columns, from the width of the grid and the text size.
  - The actions are direct children of a `WrapPanel`, so they wrap one by one. Do not group them in a horizontal `StackPanel`: it does not wrap, and a narrow window or large text cuts it off. Only Preview and Run tweaks are docked on the right.
- **Collapsible groups (OPTIMIZATION tab):** each card and switch section has a title `Border` with `Tag="CollapseHeader"` (a `DockPanel` with a `CollapseArrow` `Path` and the title `TextBlock`), followed in the same panel by a `StackPanel` with `Tag="CollapseBody"` that holds the rows.
  - `Initialize-CollapsibleGroups -RootName TweaksList` (called from `closure.ps1`) connects them into `$script:CollapsibleGroups`. A click runs `Set-CollapsibleGroup`, which hides or shows the body and turns the arrow.
  - `Invoke-SearchFilter` opens every folded group while the box holds text, and folds it again when the box is cleared.
  - A new card or section on that tab needs the same header and body, inside its `Tag="SearchGroup"` element.
- **Tabs:** the sidebar button `Tab<N>BT` opens the TabItem named `Tab<N>`, by position (`Invoke-Tabs` selects `TabNav.Items[N-1]`). The order is INFO, INSTALL, OPTIMIZATION, DEBLOAT, UPDATES, STARTUP, CONFIG. A new tab needs its button and its TabItem at the same position, and the buttons and TabItems after it renumbered. `Invoke-TogglePreset` finds the OPTIMIZATION tab by its name (`Tab3`), and `Initialize-StartupApps` connects the Startup button (`Tab6BT`).
- **STARTUP tab:** lists the apps that start with Windows, with a switch for each that applies at once.
  - `Get-StartupEntries` reads the Run keys (HKCU, HKLM and WOW6432Node), the user and common Startup folders, and the scheduled tasks with a sign-in or startup trigger, except those under `\Microsoft\`. It returns plain objects, so it runs in a background task.
  - A Run key value or Startup folder file is turned off in the `...\Explorer\StartupApproved\{Run,Run32,StartupFolder}` keys, as Task Manager does (`Set-StartupEntryState`, `Test-StartupApproved`). The entry itself is never deleted. A scheduled task is disabled or enabled.
  - The list loads when the tab is first opened (`Initialize-StartupApps`, called from `closure.ps1`) and from the Refresh button, because reading the scheduled tasks takes a second or two.
  - `Update-StartupList` builds the rows at run time, then calls `Initialize-SearchFilter` again: a second call reads the groups again but does not connect the box twice.
- **App cards and icons:** `closure.ps1` makes each INSTALL app a `CheckBox` with the `AppCardStyle` style. The template shows the element in the `Tag` (the icon) in front of the name.
  - `config/icons/<app id>.png` holds the bundled icons: 48x48, at most 8 KB, about 1 KB each. `compile.ps1` embeds them as `$appIcons`, and `Get-AppIcon -Id` decodes one into a frozen image, or returns `$null`. They need no network request.
  - An app with no bundled icon shows the first letter of its name (the `AppIconLetter` style), while WPF downloads the favicon of its `link` from Google's favicon service. The favicon replaces the letter when it arrives. A link on a code host (GitHub, GitLab, Codeberg, SourceForge) is skipped, because its favicon is the host's logo.
  - The download needs `IgnoreImageCache` and a `BypassCache` policy: without them it never finishes on PowerShell 7. `$script:AppIconDownloads` keeps each running download, keyed by its `BitmapImage`, so its events find the card.
  - `Initialize-AppCards` gives the cards their icons and tooltips after the window has shown (`ContentRendered`), 40 at a time, so they do not slow the start.
  - The icons are added by hand, one file per app. Some come from another project under its licence: do not remove `THIRD-PARTY-NOTICES.md`.
- **Available upgrades (INSTALL tab):** Check for upgrades (`CheckUpgrades`, `Invoke-CheckUpgrades`) runs `Get-AvailableUpgrades -Manager winget|choco` in a task, with the package manager picked on the tab. It lists every installed package with a newer version, not only the catalog apps.
  - winget: `Get-WinGetPackage | Where-Object IsUpdateAvailable` when the `Microsoft.WinGet.Client` module is installed, otherwise `winget upgrade --include-unknown`, read by `ConvertFrom-WingetUpgradeTable` (a Pester test covers it). That reads each row from the right, because the column positions shift with wide letters in a name, and it skips a row whose id winget cut short. Chocolatey: `choco outdated -r`.
  - `Update-UpgradesView` builds the rows in `UpgradesList`: a `Border` > `DockPanel` with the versions and a `CheckBox` (its package in `Tag`), so the INSTALL search box filters them by name. It then calls `Initialize-SearchFilter` again for `CheckboxFilter`.
  - The group (`Tag="SearchGroup"`) sits inside `UpgradesPanel`, at the top of `AppCatalog`. `UpgradesPanel` stays collapsed until the first check, because the search shows the group itself whenever its box is cleared.
  - Upgrade selected and Upgrade all (`Invoke-UpgradeAvailable [-All]`) run `Invoke-PackageUpgrade` per package and take the upgraded ones off the list. It never loads at startup: the check takes several seconds and would hold the one task slot.
- **DEBLOAT list and search:** `Invoke-Debloat.ps1` (top-level code) builds a `CheckBox` per `msAppxDebloat.json` entry in `GetDebloat`: package name in `Content`, name shown in `Tag`, `AppxLabelTemplate` as `ContentTemplate`. The removal list (`SetDebloat`) gets the same look from `Add-DebloatListEntry`. `GetDebloat` itself has `Tag="SearchGroup"`, and `closure.ps1` connects `DebloatFilter` to it with `-Config $script:AppxSearchConfig` (per checkbox name, the name shown), so the search matches both names.
- **Restore apps (DEBLOAT tab):** Restore apps... (`RestoreDebloat`, `Invoke-RestoreDebloat`) runs `Get-RemovedAppx` in a task and opens the `AppxRestorePopup` flyout with the `msAppxDebloat.json` apps the current user does not have (`Update-RestoreDebloatView`).
  - The Appx cmdlets run in Windows PowerShell (`Invoke-WindowsPowerShell`, `powershell.exe -EncodedCommand`), as `Remove-WinDebloatAPPX` does, because they do not work in PowerShell 7 without the compatibility layer.
  - `Restore-WinDebloatAPPX` registers the package again (`Add-AppxPackage -Register <AppxManifest.xml> -DisableDevelopmentMode`) when its files are still on the PC (another user's package, or a provisioned one). Otherwise it installs the app with `winget install --source msstore --id <storeId>`. An app with neither shows a disabled checkbox.
- **Power reports (INFO tab):** the Battery report and Energy report buttons run `powercfg /batteryreport` and `powercfg /energy` (60 seconds) in a task, write the HTML to `%TEMP%\win11deb-battery-report.html` or `win11deb-energy-report.html`, and open it in the browser (`Open-PowerReport`).
  - `Invoke-PowercfgReport` starts powercfg as a process and polls it, so the status bar counts the seconds and Cancel works. A report file counts as success, not the exit code: `/energy` ends with a non-zero code when it finds problems.
  - Ending powercfg leaves its ETW trace ("Power Efficiency Diagnostic Logger") running, and the next `/energy` then fails. `Stop-PowercfgProcess` stops that session too.
  - The Battery report button is collapsed in the XAML and shown by `info.ps1` only when `Win32_Battery` returns a battery.
- **Reliability history (INFO tab):** Load history (`ReliabilityRefresh`, `Invoke-ReliabilityHistory`) runs `Get-ReliabilityHistory -Days 30` in a task, and `Update-ReliabilityView` builds the groups in `ReliabilityList` with `SetResourceReference`.
  - App crashes (`Application Error` 1000), hangs (`Application Hang` 1002) and failed updates (`WindowsUpdateClient` 20) come from `Win32_ReliabilityRecords`. When that is empty or fails (the `RacTask` scheduled task collects it and can be off), the same events come from the Application and System logs. Blue screens always come from the BugCheck events (`Microsoft-Windows-WER-SystemErrorReporting` 1001), by stop code.
  - It loads only on the button, never at startup: the WMI query takes seconds and would hold the one task slot. Open Reliability Monitor runs `perfmon /rel`.
- **Boot time history (INFO tab):** Load boot times (`BootHistoryRefresh`, `Invoke-BootHistory`) runs `Get-BootHistory -Count 20` in a task. It reads event 100 of `Microsoft-Windows-Diagnostics-Performance/Operational` (`BootTime`, `MainPathBootTime`, `BootPostBootTime` in ms, `BootStartTime`), which Windows writes only after a full boot, not after Fast startup.
  - `Measure-BootHistory` (pure, a Pester test covers it) marks the boots that started after `Get-FirstTweakTime` and averages the time to desktop on each side. `Get-FirstTweakTime` reads `%LOCALAPPDATA%\win11deb\first-tweak.txt`, which `Save-TweakSnapshot` writes once, or else the oldest snapshot left.
  - `Update-BootHistoryView` builds a row per boot in `BootHistoryList`: the date, a bar (a star-sized `Grid`: time to desktop, the rest until Windows settled, the empty rest up to the slowest boot), the times and an "After tweaks" badge. The columns share their width (`SharedSizeGroup`), so the bars line up. It loads only on the button, like the Reliability history. Both cards have a Hide / Show button in the header (`ReliabilityHide`, `BootHistoryHide`, `Switch-CardList`), shown once a list has loaded, which folds the list without reading it again.
- **Copy system info (INFO tab):** the button next to the up time (`CopySystemInfo`, `Invoke-CopySystemInfo`) runs on the UI thread, because the clipboard needs it and the queries take a fraction of a second. `Get-SystemInfo` reads the facts as plain data (CIM queries that ask only for the properties they need, the `CurrentVersion` key for `CurrentBuild` + `UBR`), and `Format-SystemInfo` (pure, a Pester test covers it) turns them into one line each, with invariant numbers. It must read nothing personal: no user or computer name, serial numbers, IP or MAC addresses (a Pester test checks `Get-SystemInfo.ps1` for those property names).
- **Disk cleanup (OPTIMIZATION tab):** a card in the right column with a row per item: a `CheckBox` `Clean<Id>` and a size `TextBlock` `CleanSize<Id>` in a `Border` > `DockPanel`. `Get-DiskCleanupTargets` lists the items (Id, Name, Paths).
  - Measure (`Invoke-DiskCleanupMeasure`) runs `Measure-DiskCleanup` in a task: `Get-DiskCleanupFolderSize` per path (System.IO, skips links). Nothing is measured until the button is pressed.
  - Clean selected (`Invoke-DiskCleanupRun`) cleans the ticked items with `Invoke-DiskCleanupItem`, then measures them again. `$script:DiskCleanupSizes` keeps the last sizes, so the card can say how much was freed.
  - Windows.old and the thumbnail cache go through `Invoke-CleanMgrHandler` (`cleanmgr /sagerun:777` with only that handler's `StateFlags0777` set), because Remove-Item cannot delete them. The Run Disk Cleanup row (`DiskCleanup`, not measured) runs every other handler, except `DownloadsFolder`, `User file versions` and `Windows ESD installation files`.
  - The card replaced the tweaks `DblDeleteTempFiles`, `DblRecycleBin` and `DblDiskCleanup`, so the presets no longer clean the disk. The component store (DISM) is left out on purpose.
  - These checkboxes are not tweaks: they are not in `tweaks.json`, and Run tweaks, Clear, presets and config export ignore them.
- **DNS speed test (OPTIMIZATION tab):** Test speed on the DNS card (`DnsBenchmark`, `Invoke-DnsBenchmark`) measures the primary server of each provider in a task, one after another, and `Update-DnsBenchmarkView` lists the medians in `DnsBenchmarkList`, fastest first.
  - `Get-DnsProviders` holds the servers, for `Invoke-ApplyDNS` too. Its names must match the `ddlDNS` items in the XAML, in the same order (a Pester test checks this). Default and DHCP are one row, measured on `Get-DhcpDnsServer`.
  - `Get-DnsResponseTime` sends the query itself over UDP, with a 1 second timeout. Do not replace it with `Resolve-DnsName`, which takes about 7 seconds per query on a server that does not answer, even with `-QuickTimeout`.
  - `Measure-DnsServer` does not count the first round (it fills the server's cache), and returns `$null` (shown as "timeout") when fewer than half of the queries are answered.
- **About page, Version row:** shows the latest GitHub release, not `$ScriptVersion`. `Initialize-LatestRelease` (called from `closure.ps1`) asks the GitHub API with an async `HttpClient` request, and a `DispatcherTimer` runs `Update-LatestRelease` until the answer arrives, so no PowerShell code runs off the UI thread. Until then, or if the request fails, the row reads "Latest release" and links to `releases/latest`.
- **Tweak snapshots (rollback):** Undo tweaks sets each tweak's `OriginalValue` (the Windows default). Restore puts back the values from before a change.
  - `Save-TweakSnapshot -TweakNames -Action` reads what the given tweaks change and writes it to `%LOCALAPPDATA%\win11deb\history\<yyyy-MM-dd_HHmmss>.json`: each `registry` value with its real type, or `Exists: false` when it is missing; each `service` startup type; and each `ScheduledTask` state. It keeps the newest 10.
  - It runs at the start of the background task of Run tweaks, Undo tweaks, a switch (`Invoke-ToggleButtons`) and a dropdown (`Invoke-TweakComboBox`), and before `-Config` or `-Preset` applies its tweaks. A new place that applies tweaks should call it first too.
  - Scripts (`InvokeScript`, `UndoScript`) cannot be saved. The snapshot lists the tweaks that run them, and the restore names them in the console.
  - The Restore... button (`TweakHistoryButton`) opens the `TweakHistoryPopup` flyout (`Invoke-TweakHistoryButton`, which lists `Get-TweakSnapshots`). Restore (`Invoke-TweakSnapshotRestore`) runs `Restore-TweakSnapshot` in a task. That first saves a snapshot itself, then deletes the values that were missing and sets the others back. `OnComplete` then reads the switches (`Get-ToggleStatus`) and dropdowns again.
- **Preview (dry run):** the Preview button (`TweakPreviewButton`) next to Run tweaks opens the `TweakPreviewPopup` flyout, which lists what Run tweaks would change, without changing anything.
  - `Get-SelectedTweakNames` reads the ticked tweaks on the UI thread. Run tweaks (`Invoke-OptimizationButton`) uses it too, so both always agree.
  - `Get-TweakPreview -TweakNames [-Tweaks]` reads only `tweaks.json` and returns plain objects (`Name`, `Content`, `RequiresRestart`, `Changes` of `Kind` and `Text`): each registry value (or its deletion), service, scheduled task, firewall group, and each script by its first line. A Pester test covers it.
  - `Invoke-TweakPreviewButton` builds the rows with `SetResourceReference`, so they follow the theme and the Text size slider. With nothing ticked it shows a status bar notice. The flyout's Run tweaks button (`TweakPreviewRun`) closes it and runs `Invoke-OptimizationButton`.
- **Install and debloat results:** `Invoke-ManagePackages` and `Invoke-RemoveAppxPackages` return one result per app: `Name`, `Outcome` (`Done`, `Unchanged` or `Failed`), `Reason` and `Item` (what Retry failed runs again). Write nothing else to their output.
  - `Get-PackageExitResult` (pure, a Pester test covers it) says what a winget or Chocolatey exit code means. `winget error <code>` explains a code that is missing there. `Remove-WinDebloatAPPX` reads the packages again after the removal, so `Done` means that the app is gone.
  - `Start-PackageTask` and `Start-AppxRemovalTask` start the task, for the buttons and for Retry failed. Their `OnComplete` calls `Show-TaskResults`: the summary in the status bar (`Format-ResultSummary`) and the failed apps in `TaskFailuresPanel`, above it (`Update-TaskFailures`; without items it hides the panel).
  - `Invoke-ApplyConfig` uses the same two functions and ends with `Write-ResultSummary` in the console. A cancelled task has no result, so only the console shows what it did.
- **Restore point:** `Set-RestorePoint` returns `$true` when a restore point from today exists (created now, or there already), else `$false`. It reports a failure itself with `Write-TaskWarning`, so the caller only carries on: `Set-RestorePoint | Out-Null`. `Invoke-ApplyPreset` calls it first. The debloat makes no restore point on purpose: do not add one to `Start-AppxRemovalTask`. With `-Config`, only `DblSystemRestore` in `tweaks` creates one, so keep that tweak out of the presets.
  - It uses the `SystemRestore` CIM class (`root/default`), not `Checkpoint-Computer`, which PowerShell 7 has only through its compatibility layer. It looks for a new restore point afterwards, because Windows can report success without creating one.
  - Tests must mock `Invoke-CimMethod`, `Get-CimInstance` and `Set-ItemProperty`: a test console can be elevated.
- **OneDrive removal check:** the `InvokeScript` of `DblOneDrive` starts with `Get-OneDriveSkipReason`. When it returns a text, or fails, the script calls `Write-TaskWarning` and returns before it changes anything. Keep the check first.
  - `Get-OneDriveBlocker -Root -UserFolder` (a Pester test covers it) returns `FolderBackup` (a user folder is inside a OneDrive folder), `CloudOnly`, or `Unreadable` (a folder could not be listed, which counts as a reason too).
  - `Find-CloudOnlyItem` looks for the attribute RecallOnDataAccess (0x400000, a number because .NET Framework has no name for it). It reads only attributes and opens no file, so it downloads nothing. OneDrive folders can be reparse points, so it skips only junctions and symbolic links.
- **Pause updates (UPDATES tab):** `Invoke-PauseUpdate` writes only the `Pause*` dates, and Windows ends the pause itself. Do not write `NoAutoUpdate` there: it does not expire.
  - Earlier versions did write it. `Test-UpdatePauseLeftover` (reads only) finds what they left: `NoAutoUpdate` = 1, `AUOptions` not 1 (that pair is Disable updates), and a `PauseUpdatesExpiryTime` in the past. Without a pause date it is not touched, because an administrator may have set it.
  - `Initialize-UpdatePauseNotice` (from `closure.ps1`, on `ContentRendered`) shows the notice. `Get-UpdatePauseButton` picks the button: Restore defaults, or Apply recommended when the recommended settings are on.
- **Detect applied (OPTIMIZATION tab):** `Invoke-GetInstalledTweaks` runs `Get-TweakState` per checkbox tweak in a task. It reads only, and returns `State` (`Applied`, `Partial`, `NotApplied` or `Unknown`), `Matched` and `Total`.
  - It compares every registry value, service and scheduled task, and leaves out registry entries whose `Value` equals their `OriginalValue`, and the services and tasks this PC does not have. `DetectScript` counts as one more setting.
  - Only `Applied` tweaks are ticked. `Set-TweakPartialMark` shows "Partly applied: 12 of 45" after the label of a `Partial` one, from the checkbox's `Tag` (`PartialLabelTemplate`), so `Content` stays the label. Run tweaks, Undo, Clear and Restore remove the mark.
  - `Get-RegistryEntryValue` reads one value without creating the key, and returns a DWord as an unsigned number (the registry API returns 4294967295 as -1).
- **Disable Telemetry:** `DblTelemetry` holds only telemetry and privacy settings, and shares no registry value with another checkbox or switch (a Pester test checks it). App suggestions belong in `DblConsumerFeatures`. Its `UndoScript` calls `Reset-OldTelemetryValues`, which puts back the performance values that releases up to 2026.12.26 set, only where they are still what those releases wrote.
- **Restart needed:** after a change that needs a restart, the status bar keeps a "Restart needed to finish: ..." notice with Restart and Later buttons (`TaskRestartButton`, `TaskRestartLaterButton`).
  - Inside a task, `Request-Restart -Reason "..."` records a reason, and `Request-Restart -TweakNames` records each tweak whose `tweaks.json` entry has `RequiresRestart: true` (optional, a boolean). The reasons go to `$sync.RestartReasons`, a synchronized list. Run tweaks, Undo, a switch, a dropdown, Restore, `-Config` and `-Preset` call it, and so do Windows features, Repair Windows, the network reset and the Windows Update handlers. A new handler that needs a restart should call it too.
  - When a task ends, `Complete-BackgroundTask` calls `Update-RestartNotice`. It adds those reasons, and each pending restart of `Get-PendingRestart` (`RebootPending`, `RebootRequired`, `PendingFileRenameOperations`) that is new or changed since the window opened (`Initialize-RestartNotice`, called from `closure.ps1`), to `$script:RestartReasons`. Reasons are only added.
  - `Set-TaskStatusPanel -Mode Hidden` shows the notice instead of hiding the bar (`Mode Restart`), so it comes back after each task or notice. Later hides it until a new reason comes up.
  - Restart asks for a second press (no message box), then runs `shutdown.exe /r /t 0`. Without `/f`, Windows asks the open apps to close first.
  - In headless mode, `Invoke-ApplyConfigFile` names the reasons in the console.
  - Before it is applied, a tweak with `RequiresRestart: true` shows a small restart icon (a circular arrow) after its label (`RestartBadge` in `MainWindow.xaml`, as tall as the body text), and its tooltip ends with "Takes effect after Windows restarts." (`Invoke-SetDynamicToolTip`). `Initialize-RestartBadges` (called from `closure.ps1`, before `Initialize-SearchFilter`) gives a checkbox the `RestartLabelTemplate`, so its `Content` stays the label text, and adds the badge to the label `TextBlock` of a switch or dropdown as an inline element, which leaves its `Text` unchanged for the search.
- **Log:** `$env:TEMP\win11deb.log` (transcript).

## Coding rules and gotchas

- **Stay compatible with PowerShell 5.1.** It is a supported runtime (`closure.ps1` branches on 5.1 vs 7.1+), even though CONTRIBUTING says 7.0+. Do not use the ternary operator, `??`, `&&`/`||` pipeline chains, or `` `e `` escapes. The exception is code that runs only on 7, like `Get-Author7`.
- **StrictMode Latest is on:** reading a missing property throws an error. Guard optional JSON fields the way the codebase already does: `$obj.PSObject.Properties.Name -contains 'field'`.
  - Reading a variable that was never set is an error too. Because of `SilentlyContinue` (next rule), the error is hidden and the whole statement is skipped: an `if (-not $script:X)` on an unset `$script:X` never runs its body.
  - Give `$script:` state a starting value in `main.ps1`, next to the background task and theme state.
  - A test script without `Set-StrictMode -Version Latest` and `$ErrorActionPreference = 'SilentlyContinue'` does not catch this.
- **Errors are hidden by default:** `main.ps1` sets `$ErrorActionPreference = 'SilentlyContinue'` globally. If you need a `catch` to fire, pass `-ErrorAction Stop`. Never write an empty `catch {}`. At minimum, use `Write-Warning`.
- **Threads:** only the UI thread may touch `$psform`, `$wpf_*`, `$script:DynamicAppCheckBoxes` or `$global:FeatureControls`. Code inside a `Start-BackgroundTask` script block must not read or set controls.
  - Read the controls first, and pass plain data in `-ArgumentList`. Caller variables are not visible in the script block.
  - Update controls in `-OnComplete`, from `$Task.Result`, which is the last object the task outputs. Pass any controls `OnComplete` needs in `-State`.
- **No message boxes:** the app shows no `MessageBox` dialogs. Do not add one.
  - A task needs no "finished" dialog: the status bar reports when it has finished, been cancelled or failed.
  - A handler on the UI thread that does not start a task, or stops before it does (nothing selected, a file that cannot be read), calls `Show-TaskStatusNotice -Text "..." [-Mode Completed|Warning|Failed]` for a short notice in the status bar, plus a `Write-Host` or `Write-Warning` for the console.
  - The one exception is the Yes/No question when the window is closed while a task is running (`Initialize-BackgroundTasks`).
- **Progress and cancel:** inside a task, call `Write-TaskProgress "Doing X" -Step $i -Total $n` and `Assert-TaskNotCancelled` before each step of a loop.
  - Cancel stops the task at the next `Assert-TaskNotCancelled`. Pressing it a second time stops the task at once.
  - Cancellation stops the pipeline. Do not replace that with `throw` (`SilentlyContinue` swallows it) or `exit` (it closes the user's PowerShell console).
- **No `try` around a whole task body:** with `SilentlyContinue` and StrictMode, a failing statement is skipped and the handler carries on. Inside a `try`, even `try/finally`, the first error aborts the whole block instead. Keep `try/catch` around single operations, as the existing code does.
- **Running tweak code:** run JSON script strings through `Invoke-Scripts` (which builds a `[scriptblock]::Create`), not through `Invoke-Expression`.
- **`Start-Sleep` is overridden:** `functions/private/helper/Start-Sleep.ps1` replaces the built-in with a progress-bar version that only accepts positional seconds. `Start-Sleep -Milliseconds` does not work in the compiled script. Use `[System.Threading.Thread]::Sleep()` instead.
- **No `x:Null` in the XAML:** `main.ps1` replaces every `x:N` with `N` before loading (for `x:Name`), so `{x:Null}` becomes `{Null}` and the window fails to load. Leave the setter out, or use a resource (for focus, `{StaticResource FocusRing}`).
- **Colours:** in `MainWindow.xaml`, use a brush token with `{DynamicResource XBrush}`. Do not use a hex value or `StaticResource`, because the element would then keep its dark colour in light mode. A new token needs an entry in both palettes (the top-level brushes and `LightPalette`). In code, use `$element.SetResourceReference(<property>, "XBrush")` (see `Set-TaskStatusPanel`). The red hover of the Close button is the only hardcoded colour, because Windows uses that red in both modes.
- **Icons in buttons:** put a `Path` with `Style="{StaticResource ButtonIcon}"` and an icon geometry (`Icon...`, drawn on 24x24) in a `Canvas Width="24" Height="24"`, inside a 14x14 `Viewbox`, next to the button text in a horizontal `StackPanel` (see the DEBLOAT Actions card). `ButtonIcon` takes the stroke from the button's `Foreground`, so the icon follows the button style, the theme and the disabled look.
- **Text sizes:** in `MainWindow.xaml`, give text a size with `{DynamicResource FontSize...}`, never a number, or it keeps its size when the Text size slider moves. The Text size flyout is the only exception, and so is the letter of an app icon (`AppIconLetter`), which a `Viewbox` fits to the icon. A new token only needs a `sys:Double` entry whose name starts with `FontSize` or `LineHeight`.
- **Registry helpers:** use `Set-RegistryValue` for registry writes. Use `<RemoveEntry>` as the value to delete a registry value. Use `Set-WinService`, `Set-ScheduledTaskState` and `Set-FirewallRule` for the other kinds of change. Do not rename `Set-ScheduledTaskState` back to `Set-ScheduledTask`, because that name collides with the built-in ScheduledTasks module cmdlet.
  - Windows reads the visual effects (`UserPreferencesMask`, `DragFullWindows`, `MinAnimate`) only at sign-in. A tweak that writes them must end its `InvokeScript` and `UndoScript` with `Update-VisualEffects`, which applies them to the running session (see `DblDisplay`).
- **Public functions** carry comment-based help (`.SYNOPSIS`, and `.PARAMETER`/`.EXAMPLE` where useful). Generally there is one function per file, and the file is named after the function.
- **Odd names to preserve:** several names look like typos but other code depends on them. Do not "fix" them unless you change every reference:
  - The function `Invoke-ToggleXboxPreseta`, defined in `Invoke-ToggleXboxPreset.ps1`.
  - The parameter `Invoke-ManageInstall -PackageManger`.
  - The XAML panel name `congif_p03`, which `feature.json` uses.

## Recipes

### Add an optimization tweak (CheckBox)

1. Add an entry to `config/tweaks.json`. The key is the control name, by convention `Dbl<Name>`.
   - **Required fields:** `Type: "CheckBox"`, `Content`, `Description`, and `EnableMessage` and/or `DisableMessage`.
   - **Action keys:** `registry` (an object or an array of `{Path, Name, Value, OriginalValue, Type}`), `service` (`[{Name, StartupType, OriginalType}]`), `ScheduledTask` (`[{Name, State, OriginalState}]`), `InvokeScript` and `UndoScript` (arrays of script strings).
   - Write action keys with the exact casing shown here: `registry` and `service` are lowercase.
   - Always fill in the `Original*` and undo fields, because Undo and Detect applied (`Get-TweakState`) depend on them.
   - Add a `DetectScript` (one script string) when the tweak only runs a script, or Detect applied cannot check it (a Pester test checks this). It must only read, and return `$true` when the tweak is applied and `$false` when it is not. Return nothing when the system cannot tell: a missing service or app proves that the tweak ran only when Windows ships it. It can call the tool's functions, such as `Get-RegistryEntryValue`.
   - Checkbox or switch: use a switch for something Windows itself offers as on or off and that is a matter of taste. Use a checkbox for a set of values, a one-way script, or anything a preset must hold.
   - Add `"RequiresRestart": true` when the change only takes effect after Windows restarts (a sign-out or an Explorer restart is not enough). Its label then shows a small restart icon, and applying or reverting the tweak shows the "Restart needed" notice. It works the same on switches and dropdowns.
2. Add a `<CheckBox Name="<same key>" .../>` to the OPTIMIZATION tab (`Tab3`) in `xaml/MainWindow.xaml`. Tweak checkboxes are **not** generated. Copy the attributes from a neighbouring checkbox. The tooltip is filled in from `Description` when the window loads. Put it in a card that has `Tag="SearchGroup"`, or the search box does not find it.
3. Optionally add the key to the presets in `config/preset.json`:
   - `fastPresetButton`: the recommended set for most users.
   - `megaPresetButton`: everything in Fast, plus PowerShell 7, OneDrive removal, Explorer and look tweaks, and UAC and hibernation off.
   - `ultraPresetButton`: everything in Mega, plus browser debloat, Copilot, search indexing, notifications, network (IPv6, Teredo) and dual-boot tweaks.
   - `laptopPresetButton`: a separate set, not part of the Fast, Mega, Ultra chain: the privacy and service tweaks of Fast, plus no background apps. It leaves out what costs battery or matters on a laptop: `DblHiber`, `DblPower`, `DblNetworkThrottling`, `UltimatePerformance`, `DblDisableBitLocker` and `DblLocTrack`.
   - Each list is complete on its own: a tweak in Fast must also be added to Mega and Ultra (a Pester test checks this). Laptop is outside that rule. Keep each list in `tweaks.json` order, the order the tweaks run in.
   - Tweaks run in `tweaks.json` order, so a later tweak can undo an earlier one in the same run. `DblServicesManual` runs near the end, so it must not list services that other tweaks change (`DiagTrack`, `WerSvc`, `WSearch`, `lfsvc`), nor services that Windows ships disabled (`RemoteRegistry`, `RemoteAccess`, `ssh-agent`, `NetTcpPortSharing`). `DblDisableTeredo`, `DblIPv46` and `DblIPv6` all write `DisabledComponents`, so `DblIPv6` (255, all of IPv6 off) stays last of the three.
   - A preset can only hold `CheckBox` tweaks: `Invoke-TogglePreset` sets `IsChecked`, and on a switch or dropdown that would apply the change at once. A Pester test checks this.
   - Only one preset can be on. Turning one on turns off the preset that was on and unticks that preset's tweaks, then ticks its own (`Invoke-TogglePreset`).
   - A new preset needs a `<ToggleButton>` tile in `PresetTiles` (the command bar), an entry in `$script:PresetNames` (`main.ps1`) and a case in `Invoke-ToggleButtons`.

### Add a toggle tweak

Use `Type: "Toggle"` in `tweaks.json` with `EnableMessage` and `DisableMessage`. Put `DefaultState` inside the first `registry` entry; it is used when the registry value matches neither `Value` nor `OriginalValue`. Then add a `<ToggleButton Name="<key>">` to the XAML, in a switch row (`SettingRow` border) inside a section that has `Tag="SearchGroup"`. Routing works automatically through the `Invoke-ToggleButtons` default branch. A `registry` entry with `"ReadOnly": true` is never written, it only helps to tell the state: use it for a value that Windows protects. When the state is not the wanted one after the change, `Set-TweakToggle` warns in the status bar.

**A value that Windows does not let an app write** (`AllowNewsAndInterests` in `ToggleTaskbarWidgets`) takes `"GroupPolicy": true` in its `registry` entry (switches only). `Set-GroupPolicyValue` then sets it in the local Group Policy, through the API of the Group Policy editor, and runs `gpupdate`; snapshots and Restore use it too. Windows Home has no local Group Policy, so there the switch only warns. The UCPD driver refuses direct writes to that value and to `TaskbarDa`. The policy `DisableWidgetsBoard` can be written, but does not hide the button on 26H2.

### Add a dropdown tweak

Use a dropdown when a setting has more than two states (see `ComboMultiplaneOverlay`). The choice applies as soon as the user picks it, like a toggle.

1. Add an entry to `config/tweaks.json`. The key is the control name, by convention `Combo<Name>`.
   - `Type: "ComboBox"`, `Content`, `Description`.
   - `ComboItems`: an array of option names, in the order the dropdown shows them.
   - `ComboDescriptions` (optional): an object keyed by option name. Each text becomes that option's tooltip.
   - `registry`: an array of `{Path, Name, Type, DefaultValue, Values}`. `Values` is an object keyed by option name and needs a value for **every** option (a Pester test checks this). Use `<RemoveEntry>` to delete the value. `DefaultValue` (optional) is a value that Windows treats the same as no value, so it matches `<RemoveEntry>`.
2. Add the dropdown to the XAML inside a card or section with `Tag="SearchGroup"`, as a `Border` whose panel holds the label `TextBlock` and an empty `<ComboBox Name="<same key>"/>`. That `Border` makes it a search row. Do not add items in the XAML; they come from `ComboItems`.
3. The dropdown shows the first option whose `Values` all match the registry. When none matches, it shows no option.

### Add an installable app

Add an entry `{id, category, content, link, winget, choco, description}` to `config/applications.json`. `link` is the app's website, as an `https` URL (a Pester test checks it). Use `"choco": ""` if the app has no Chocolatey package. `category` must be one of the 10 categories hardcoded in `scripts/closure.ps1`, or the app is **silently skipped**. To add a new category, you must create its XAML panel, header, arrow and filter button, wrap the header and panel in a `<StackPanel Tag="SearchGroup">` for the search box, add it to all four category maps in `closure.ps1`, and add its panel to `$script:AppCatalogPanels` in `Initialize-ResponsiveLayout`.

Then add its icon by hand: save it as `config/icons/<id>.png`, a 48x48 PNG of at most 8 KB with a transparent background (a Pester test checks the size, and `compile.ps1` checks the name), and recompile. Check that it shows on both the dark and the light cards. An app with no icon file still works: it shows its favicon or its letter.

### INSTALL presets

The Lite, Developer and Gaming switches on the INSTALL tab work like the OPTIMIZATION presets. `config/appPreset.json` holds one list of app ids per switch, keyed by the switch name (`litePresetButton`, `devPresetButton`, `gamingPresetButton`). `Invoke-ToggleAppPreset` ticks or unticks them.

- Only one preset can be on. Turning one on turns off the preset that was on and unticks that preset's apps, then ticks its own. Turning a preset off unticks only its own apps.
- An app whose checkbox is disabled (no Chocolatey package while Chocolatey is selected) is not ticked.
- Clear selection turns every preset off (`Invoke-ClearProgramsButton`).
- To add an app to a preset, add its `id` to the list. A Pester test checks that every id is in `applications.json` and is listed once.
- A new preset needs a `<ToggleButton>` in the Presets section of the INSTALL tab, an entry in `$script:AppPresetNames` (`main.ps1`), a case in `Invoke-ToggleButtons` and a list in `appPreset.json`.

### Add a debloat AppX entry

Add `{id, name, content, storeId}` to `config/msAppxDebloat.json`.

- `name` is the AppX package name (the package family name without the `_<publisher id>` part). It stays the checkbox's `Content`, because the debloat code, the removal list and the config files use it.
- `content` is the name the tab shows, above the package name (`AppxLabelTemplate`, from the checkbox's `Tag`). The list is shown sorted by it, and the search box finds an app by either name.
- `id` becomes the checkbox's WPF `Name`: the name without dots and hyphens, with `Appx` in front when it starts with a digit (`Appx4DF9E0F8Netflix`). WPF refuses any other character, and the window would not load. A Pester test checks it.
- `storeId` (optional) is the app's Microsoft Store id (12 letters and digits, check it with `winget show --source msstore --id <storeId>`): Restore apps installs the app from the Store with it when its package is gone from the PC. Leave it out when the Store does not offer the app. A Pester test checks that each `storeId` is unique.

- The list holds the removable apps that ship with the current Windows 11 release, and the apps Windows installs or pins in Start for a new account (Spotify, Netflix, WhatsApp, Candy Crush, ...), sorted by `name` (a Pester test checks it). Remove entries when Microsoft stops shipping the app. The package name and Store id of a Store app can be read from `https://displaycatalog.mp.microsoft.com/v7.0/products?bigIds=<storeId>&market=US&languages=en-US` (`Properties.PackageFamilyName`).
- Keep out what Windows or this tool needs: the Microsoft Store, App Installer (winget), Windows Security, Edge, the media codecs and system packages (`NonRemovable` in `Get-AppxPackage`). Microsoft Teams stays out too: `Invoke-UninstallTeams` removes it on every debloat run.
- `Remove-WinDebloatAPPX` matches `*<name>*`, so pick a `name` that matches no other package.
- `essential: true` (optional) marks an app most people use: the Recommended preset (`Invoke-ToggleRecommendedPreset`) ticks every app except these. Today: Calculator, Camera, Clock, Notepad, Paint, Photos, Snipping Tool, Terminal, Sound Recorder, Media Player, Sticky Notes, Outlook, Phone Link and Cross Device, Quick Assist, Family Safety, Microsoft Copilot, Movies & TV, and the Xbox app with its sign-in parts and Game Bar. A Pester test checks that Calculator, Photos, Notepad, Snipping Tool and Paint stay essential.
- The Xbox preset keeps the apps in `$xboxApps` (`Invoke-ToggleXboxPreset.ps1`). If you rename an Xbox entry, rename it there too.
- The two presets (`ToggleRecommendedPreset`, `ToggleXboxPreset`, routed in `$script:CheckboxActions`) are exclusive: turning one on turns the other off. Select all and Clear turn both off. Setting `IsChecked` in code raises no `Click`, so it does not run the other preset.

### Add a Windows feature

Add an entry to `config/feature.json` with `Type`, a `Category` set to the XAML StackPanel name, `Content`, `Description`, `EnableMessage`, and `feature: [<optional feature names>]`. The checkbox is generated automatically. `Invoke-FeatureEntry` applies an entry (`registry`, `InvokeScript`, then each name in `feature`), for the Install button and for `-Config`. A new action key goes there.

### Add a config-panel button

1. Add a `<Button Name="X">` to the XAML.
2. Add an entry `'wpf_X' = { ... }` to `$script:ButtonActions` in `main.ps1`. If the action is slow and does not read controls, wrap it: `{ Start-BackgroundTask -Name "Do X" -ScriptBlock { Invoke-X } }`. If it reads controls, read them inside the function, then call `Start-BackgroundTask` there (see the next recipe).
3. If the button opens a legacy panel, add a `switch` case in `functions/public/config/Invoke-Configs.ps1`, plus a `config/configuration.json` entry for its tooltip.

### Run a slow handler in the background

Follow the pattern of `Invoke-installButton`, `Invoke-OptimizationButton` or `Invoke-GetInstalledTweaks`:

```powershell
function Invoke-DoThings {
    $names = @(...)                                   # 1. UI thread: read the controls
    Start-BackgroundTask -Name "Do things" -ArgumentList @{ Names = $names } -ScriptBlock {
        param($Names)                                 # 2. worker: no controls here
        for ($i = 0; $i -lt $Names.Count; $i++) {
            Assert-TaskNotCancelled
            Write-TaskProgress "Doing $($Names[$i])" -Step ($i + 1) -Total $Names.Count
            # ... the work ...
        }
        [PSCustomObject]@{ Done = $Names }            # last output = $Task.Result
    } -OnComplete {
        param($Task)                                  # 3. UI thread: update controls
        if ($Task.Status -ne "Completed") { return }  # Completed, Cancelled or Failed
        # ... use $Task.Result ...
    }
}
```

### Add a new function

Put the function in the right `functions/private|public/<area>/` folder as `<Verb-Noun>.ps1`. If it has to be in place before `main.ps1` runs, it needs to live in `scripts/` instead, because function files load **after** `main.ps1`.

After any of these recipes, compile, run the smoke test, and run the Pester tests.

## Branches, versions, commits

- `dev` is where work happens. `main` is stable. `vukilis.com/win11dev` serves `dev` and `vukilis.com/win11deb` serves `main`. Pull requests target `dev`.
- When you merge `dev` into `main`, set `$branch = "main"` in `scripts/main.ps1`, then recompile. On `dev`, keep `$branch = "dev"`. Do not change `$branch` as a side effect of other work.
- **Release name:** a release is named by its date, as `Release YYYY.MM.DD` (dots, not dashes). There are no version numbers any more; 5.0 was the last one.
  - Update both places in `scripts/start.ps1`: the `.NOTES` `Version` line and `$ScriptVersion = "Release YYYY.MM.DD"`. The title bar, the About page, the console banner and Copy system info show `$ScriptVersion`. Do not write `[DEV]` there: `scripts/main.ps1` adds it when `$branch` is `"dev"`.
  - Add a new section to `CHANGELOG.md` ([Keep a Changelog](https://keepachangelog.com/en/1.1.0/) format), headed `## Release YYYY.MM.DD`. A release from `dev` gets `[DEV]` after it, as in `## Release 2026.12.04 [DEV]`.
  - If a section for the same date already exists, add the changes to it instead of starting a second one.
  - Recompile.
- Commit messages use Conventional Commits: `feat(ui): ...`, `fix(config): ...`, `refactor(...)`, `chore: ...`, `docs: ...`.
