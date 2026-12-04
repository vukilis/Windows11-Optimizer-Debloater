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

**Do not launch the GUI or run `-Config`.** `win11deb.ps1` (without `-SmokeTest`) self-elevates through UAC and applies real changes to the machine: registry, services, AppX removal, Windows Update. Headless `-Config <file.json>` also applies real changes. If you need to see a change working, ask the user to run it.

## Layout

```
compile.ps1            build script -> win11deb.ps1
win11deb.ps1           GENERATED artifact (committed)
scripts/start.ps1      self-elevation, transcript log, $ScriptVersion
scripts/main.ps1       XAML load, wpf_* variable binding, event routing, INSTALL tab generation
scripts/closure.ps1    PS version banner, admin warning, -Config headless path, ShowDialog()
functions/private/     internal helpers (helper, installs, debloat, optimization, config)
functions/public/      UI handlers (info, installs, debloat, optimization, updates, config)
config/*.json          data-driven definitions (tweaks, presets, features, config buttons, apps, appx)
xaml/MainWindow.xaml   entire UI (~2600 lines)
tests/Core.Tests.ps1   Pester JSON validation tests
speed-test.ps1         measures GUI startup time (dev utility, not compiled)
cursor.zip, edgeremoval.bat, *.ico, logo*.png   runtime assets, downloaded from GitHub raw URLs
```

`CONTRIBUTING.md` mentions `functions/public/services/`, but that folder does not exist.

## How the build concatenates (order matters)

`compile.ps1` writes, in this order:

1. The script header, with the `param([switch]$SmokeTest, [string]$Config)` block, `#requires -Version 5.1`, and `Set-StrictMode -Version Latest`.
2. The embedded JSON:
   - `$programs` and `$appx` are arrays of JSON **strings**, so each item needs `| ConvertFrom-Json`.
   - `$tweaks`, `$preset`, `$feature`, `$configuration` and `$applications` are parsed objects held in `@' ... '@` here-strings.
3. The `-SmokeTest` early exit.
4. `scripts/start.ps1`, then `scripts/main.ps1`.
5. The function folders, in this order: `private/helper` → `public/info` → `private|public/installs` → `debloat` → `optimization` → `public/updates` → `private|public/config`. Files within each folder are in alphabetical order.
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
  - **ToggleButton:** `Invoke-ToggleButtons` handles a few special cases (About, presets). Every other ToggleButton falls through to a lookup of `tweaks.json[<Name>]`. On checked it applies `registry[].Value`, `InvokeScript`, `service[].StartupType` and `firewall[]`. On unchecked it applies `OriginalValue`, `UndoScript`, `OriginalType` and the inverted firewall action.
  - **CheckBox:** `Invoke-Checkbox` only routes the debloat/install preset checkboxes in `$script:CheckboxActions`. Tweak checkboxes do nothing on click. `Invoke-OptimizationButton` reads them later by name (`Get-Variable wpf_<key>`).
- **Shared state:** `$sync.configs.{tweaks,preset,feature,configuration,applications}`, `$script:DynamicAppCheckBoxes`, `$global:FeatureControls`, and `$script:HeadlessMode` (when set, `Invoke-MessageBox` skips dialogs).
- **Background tasks:** slow work runs in a background runspace so the window stays responsive. `Start-BackgroundTask -Name -ScriptBlock [-ArgumentList] [-OnComplete] [-State]` starts it. The helpers are the `*BackgroundTask*` and `*Task*` files in `functions/private/helper/`.
  - `closure.ps1` calls `Initialize-BackgroundTasks` before `ShowDialog()` and `Close-BackgroundTasks` after it.
  - The pool has one STA thread, so only one task runs at a time. Starting a second task shows a "still running" dialog and returns `$false`.
  - The worker gets every function this run defines, plus `$sync`, `$programs`, `$appx`, `$branch` and `$ScriptVersion`. It does **not** get WPF controls.
  - `$script:BaselineFunctions` (top of `main.ps1`) holds the functions that existed before the run, with their script blocks. A function the run defines again gets a new script block, so it is still copied. This matters when an earlier `iwr ... | iex` run in the same console left its functions in the global scope.
  - A `DispatcherTimer` (`Update-BackgroundTaskStatus`) drives the status bar at the bottom of the window: `TaskStatusPanel`, `TaskStatusText`, `TaskProgressBar` and `TaskCancelButton` in the XAML.
  - When the task ends, `Complete-BackgroundTask` reports the outcome, runs `OnComplete` on the UI thread, and shows the dialogs the task requested.
  - In headless mode (`-Config`), and when called from inside a task, `Start-BackgroundTask` runs the script block inline.
- **`$branch`** (top of `scripts/main.ps1`) selects which GitHub branch the XAML, logo and icons are downloaded from. It is `"dev"` on `dev` and `"main"` on `main`. Two places hardcode the branch instead: `Invoke-ShortcutApp.ps1` and the cursor tweak scripts in `tweaks.json` (`raw/dev/cursor.zip`).
- **Theme:** the window follows the Windows app mode (`AppsUseLightTheme` under `HKCU:\...\Themes\Personalize`).
  - `MainWindow.xaml` holds both palettes: the top-level brushes are the dark palette and the default look, and the `LightPalette` dictionary holds the light brushes under the same keys.
  - `Initialize-AppTheme` (called from `closure.ps1`) applies the current mode and checks it every 2 seconds, so the window also follows a change made while it is open, including through the `ToggleDarkMode` toggle.
  - `Set-AppTheme` swaps the brushes and the logos: `logo-light.png` (gold) in dark mode, `logo.png` (blue) in light mode.
- **Text size:** the `FontSizeButton` in the title bar opens the `FontSizePopup` flyout, whose slider sets the text size from 80 to 150 %.
  - `MainWindow.xaml` keeps every text size in a `sys:Double` token (`FontSizeCaption`, `FontSizeBody`, ..., `LineHeightBody`).
  - `Set-FontScale` sets every resource whose name starts with `FontSize` or `LineHeight` to its design value times the scale. `Initialize-FontScale` (called from `closure.ps1`) connects the slider, the percent label and the Reset button.
  - The flyout's own text has fixed sizes, so the slider does not move under the mouse while the window resizes its text.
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
  - `Invoke-MessageBox` is safe inside a task: the dialog is queued and shown when the task ends.
- **Progress and cancel:** inside a task, call `Write-TaskProgress "Doing X" -Step $i -Total $n` and `Assert-TaskNotCancelled` before each step of a loop.
  - Cancel stops the task at the next `Assert-TaskNotCancelled`. Pressing it a second time stops the task at once.
  - Cancellation stops the pipeline. Do not replace that with `throw` (`SilentlyContinue` swallows it) or `exit` (it closes the user's PowerShell console).
- **No `try` around a whole task body:** with `SilentlyContinue` and StrictMode, a failing statement is skipped and the handler carries on. Inside a `try`, even `try/finally`, the first error aborts the whole block instead. Keep `try/catch` around single operations, as the existing code does.
- **Running tweak code:** run JSON script strings through `Invoke-Scripts` (which builds a `[scriptblock]::Create`), not through `Invoke-Expression`.
- **`Start-Sleep` is overridden:** `functions/private/helper/Start-Sleep.ps1` replaces the built-in with a progress-bar version that only accepts positional seconds. `Start-Sleep -Milliseconds` does not work in the compiled script. Use `[System.Threading.Thread]::Sleep()` instead.
- **Colours:** in `MainWindow.xaml`, use a brush token with `{DynamicResource XBrush}`. Do not use a hex value or `StaticResource`, because the element would then keep its dark colour in light mode. A new token needs an entry in both palettes (the top-level brushes and `LightPalette`). In code, use `$element.SetResourceReference(<property>, "XBrush")` (see `Set-TaskStatusPanel`). The red hover of the Close button is the only hardcoded colour, because Windows uses that red in both modes.
- **Text sizes:** in `MainWindow.xaml`, give text a size with `{DynamicResource FontSize...}`, never a number, or it keeps its size when the Text size slider moves. The Text size flyout is the only exception. A new token only needs a `sys:Double` entry whose name starts with `FontSize` or `LineHeight`.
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
   - Always fill in the `Original*` and undo fields, because Undo and "Get Installed Tweaks" depend on them.
2. Add a `<CheckBox Name="<same key>" .../>` to the OPTIMIZATION tab (`Tab4`) in `xaml/MainWindow.xaml`. Tweak checkboxes are **not** generated. Copy the attributes from a neighbouring checkbox. The tooltip is filled in from `Description` when the window loads.
3. Optionally add the key to `megaPresetButton` and/or `fastPresetButton` in `config/preset.json`.

### Add a toggle tweak

Use `Type: "Toggle"` in `tweaks.json` with `EnableMessage` and `DisableMessage`. Put `DefaultState` inside the first `registry` entry; it is used when the registry value matches neither `Value` nor `OriginalValue`. Then add a `<ToggleButton Name="<key>">` to the XAML. Routing works automatically through the `Invoke-ToggleButtons` default branch. Initial state comes from `Get-ToggleStatus`.

### Add an installable app

Add an entry `{id, category, content, winget, choco, description}` to `config/applications.json`. Use `"choco": ""` if the app has no Chocolatey package. `category` must be one of the 10 categories hardcoded in `scripts/main.ps1`, or the app is **silently skipped**. To add a new category, you must create its XAML panel, header, arrow and filter button, and add it to all four category maps in `main.ps1`.

### Add a debloat AppX entry

Add `{id, name}` to `config/msAppxDebloat.json`. `name` is the AppX package name, and the checkbox shows it. `id` is the name without dots.

- The list holds the removable apps that ship with the current Windows 11 release, sorted by `name`. Remove entries when Microsoft stops shipping the app.
- Keep out what Windows or this tool needs: the Microsoft Store, App Installer (winget), Windows Security, Edge, the media codecs and system packages (`NonRemovable` in `Get-AppxPackage`). Microsoft Teams stays out too: `Invoke-UninstallTeams` removes it on every debloat run.
- `Remove-WinDebloatAPPX` matches `*<name>*`, so pick a `name` that matches no other package.
- The Xbox preset keeps the apps in `$xboxApps` (`Invoke-ToggleXboxPreset.ps1`). If you rename an Xbox entry, rename it there too.

### Add a Windows feature

Add an entry to `config/feature.json` with `Type`, a `Category` set to the XAML StackPanel name, `Content`, `Description`, `EnableMessage`, and `feature: [<optional feature names>]`. The checkbox is generated automatically.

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
  - Update both places in `scripts/start.ps1`: the `.NOTES` `Version` line and `$ScriptVersion = "Release YYYY.MM.DD"`. The title bar, the About page and the console banner show `$ScriptVersion` as it is.
  - Add a new section to `CHANGELOG.md` ([Keep a Changelog](https://keepachangelog.com/en/1.1.0/) format), headed `## Release YYYY.MM.DD`. A release from `dev` gets `[DEV]` after it, as in `## Release 2026.12.04 [DEV]`.
  - If a section for the same date already exists, add the changes to it instead of starting a second one.
  - Recompile.
- Commit messages use Conventional Commits: `feat(ui): ...`, `fix(config): ...`, `refactor(...)`, `chore: ...`, `docs: ...`.
