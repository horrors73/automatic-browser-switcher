# Link router: tests and decisions

**EXPERIMENT on branch `link-router`. Never release from this branch.** The released app (1.8.3 on `main`) is unchanged.

## What it is

`SwitchRouter.exe` is registered as a browser and chosen once as the Windows default. Every web link then comes to it, and it passes the link to Brave or Google Chrome, whichever is switched on. Switching only rewrites a saved choice (`%LOCALAPPDATA%\AutomaticBrowserSwitcherRouterTest\choice.txt`), so no Windows Settings window is needed.

Files: `SwitchRouter.cs` (links, registration), `Toggle.cs` (switch and capsule), `build.ps1`, `Install-RouterTest.ps1`, `Uninstall-RouterTest.ps1`, `Set-DefaultForTest.ps1`, `Test-Router.ps1`.

## Decisions

| # | Decision | Why |
|---|---|---|
| 1 | Compiled C# with the compiler built into Windows (.NET Framework 4) | Every link waits for the router; PowerShell would add 0.3 s or more per link. Nothing to install |
| 2 | Hand links on with each browser's own registered command (`--single-argument %1`) | Exactly what Windows does, so a link can never be read as a browser option |
| 3 | Only `http://` and `https://` links; anything else is refused with a message | A program that receives every link must not open `file:`, `javascript:` or option-like text |
| 4 | Separate test identity (name, folders, registry entries, lock) | Cannot clash with the installed app or its pin |
| 5 | A switch writes the choice first, then shows the capsule, and updates shortcut icons after the capsule closes | The switch counts the moment the choice is saved; SPIDER's trace of the app showed icon work before the animation costs up to 1.1 s |
| 6 | Opening a link never loads the window code | Keeps each link fast and light (11 to 17 MB) |
| 7 | Uninstall refuses to unregister while the router is still the default | Otherwise every link would break |
| 8 | Tests never close the user's browsers | They may hold unsaved work; the closed-browser case is tested only where a browser is already closed |

## Tests

### Main PC (i5-9500, 6 cores, 23 GB, Windows 11 build 26200), both browsers open

| Test | Result |
|---|---|
| 15 link cases (valid, odd, malicious) in dry run | All handled as expected |
| Router start for a link | about 41 to 47 ms |
| Links through the router, 4 rounds alternating browsers | All landed in the right browser; page requested after 128 to 207 ms |
| Links straight to the browser (no router), 4 each | Brave 78 to 127 ms, Chrome 66 to 131 ms |
| Router's cost per link | roughly 70 ms |
| Switch, 4 times | Choice saved after 0.11 to 0.17 s; capsule closed after about 3.2 s; peak memory 74 MB |
| Released app, for comparison | Default changed after about 4.0 s; process ended 8.1 s; about 300 MB with Settings |
| Making the router the default with Settings automation | Works (same button as for browsers) |

### SPIDER (i5-7200U, 2 cores, 7.9 GB)

Pending.

## Open questions

- Quieting the browsers' "make me default" prompts with the Chromium policy `DefaultBrowserSettingEnabled`. To be tested with and without.
- Closed-browser case: a link while the chosen browser is not running.
