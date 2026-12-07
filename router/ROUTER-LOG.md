# Link router: tests and decisions

**EXPERIMENT on branch `link-router`. Never release from this branch.** The released app (1.8.3 on `main`) is unchanged.

## What it is

`SwitchRouter.exe` is registered as a browser and chosen once as the Windows default. Every web link then comes to it, and it passes the link to Brave or Google Chrome, whichever is switched on. Switching only rewrites a saved choice (`%LOCALAPPDATA%\AutomaticBrowserSwitcherRouterTest\choice.txt`), so no Windows Settings window is needed.

Files in `router\`:

| File | Purpose |
|---|---|
| `SwitchRouter.cs` | Links, registration, the saved choice |
| `Toggle.cs` | The switch and its capsule |
| `build.ps1` | Builds `dist\SwitchRouter.exe` with the C# compiler in Windows |
| `Install-RouterTest.ps1` | Installs for this user; `-MakeDefault` presses "Set default" |
| `Uninstall-RouterTest.ps1` | Puts Brave or Chrome back as the default first, then removes everything |
| `Test-Router.ps1` | Safe checks; `-Live` and `-Baseline` measure real links and switches |
| `Set-DefaultForTest.ps1` | Test helper: makes Router, Brave or Chrome the default |
| `Test-BrowserPrompts.ps1` | Opens a browser with a throwaway profile and captures its window |
| `Record-Capsule.ps1` | Captures 12 frames of the capsule during a switch |

To try it: `router\Install-RouterTest.ps1 -MakeDefault`, then use the **Switch Browser (router test)** desktop shortcut. To remove: `router\Uninstall-RouterTest.ps1 -RestoreTo Brave`. While the router is the default, don't use the normal Switch Browser button: it makes Brave or Chrome the default again (the router's switch then warns and does nothing).

## Decisions

| # | Decision | Why |
|---|---|---|
| 1 | Compiled C# with the compiler built into Windows (.NET Framework 4) | Every link waits for the router; PowerShell would add 0.3 s or more per link. Nothing to install |
| 2 | Hand links on with each browser's own registered command (`--single-argument %1`) | Exactly what Windows does, so a link can never be read as a browser option |
| 3 | Only `http://` and `https://` links; anything else is refused with a message | A program that receives every link must not open `file:`, `javascript:` or option-like text |
| 4 | Separate test identity (name, folders, registry entries, lock) | Cannot clash with the installed app or its pin |
| 5 | A switch saves the choice first, then shows the capsule, and updates shortcut icons after the capsule closes | The switch counts the moment the choice is saved; SPIDER's trace of the app showed icon work before the animation costs up to 1.1 s |
| 6 | Opening a link never loads the window code | Keeps each link fast and light (11 to 17 MB) |
| 7 | Uninstall refuses while http or https links still go to the router | Otherwise links would break (review point from the SPIDER session) |
| 8 | Tests never close the user's browsers | They may hold unsaved work. The closed-browser case was tested on SPIDER, where the browsers happened to be closed |
| 9 | **No browser policies** to silence "make me default" prompts | Tested both ways on the main PC with the router as default: neither Brave nor Chrome showed a default prompt, with or without the `DefaultBrowserSettingEnabled` policy, over two launches of a fresh profile. A policy would add "managed by your organization" for no seen benefit. Instead the switch warns if the router has lost the default. Revisit if a prompt appears in daily use |
| 10 | The router counts as default only when both http and https go to it | A half-set default would send some links around the router |
| 11 | Test helper closes only Settings windows it opened, found by window, not by process | The Settings process stays in the background after its window closes |
| 13 | **Replaces 9.** Optional policies for this user (`Install-RouterTest.ps1 -QuietBrowsers`, via `Set-QuietBrowsers.ps1`) for Brave, Chrome, Edge (`DefaultBrowserSettingEnabled = 0`) and Firefox (`DontCheckDefaultBrowser = 1`) | The user's own Brave showed "Brave isn't your default browser" with the router as default, so 9's fresh-profile test was not enough. A launch flag would only cover browsers the router starts; the policy covers every start. Windows normally lets only administrators write policies, even per-user (SPIDER round 3 refused it; the main PC allows it because something earlier granted this account full control). So the helper asks for admin once when needed, before anything else is installed, and writes to the user's own hive by SID. Values that already existed are left alone; every value and key it creates is recorded, and uninstall removes exactly those (keys only while empty). Confirmed on each browser's own policy page (status OK) with hidden throwaway copies (`Test-BrowserPolicy.ps1`) |
| 12 | Keep the capsule timing of the released app (about 3.2 s on screen) | The switch itself is done in about 0.1 s; the capsule is only the confirmation. A shorter capsule is a matter of taste for the user |

## Tests

### Main PC (i5-9500, 6 cores, 23 GB, Windows 11 build 26200), Brave and Chrome both open

| Test | Result |
|---|---|
| 15 link cases (valid, odd, malicious) in dry run | All handled as expected |
| Router start for a link | 41 to 47 ms |
| Links through the router, 8 rounds over two runs, alternating browsers | All landed in the right browser (checked by the browser's own Sec-CH-UA header); page requested after 128 to 207 ms |
| Links straight to the browser (no router), 4 each | Brave 78 to 127 ms, Chrome 66 to 131 ms |
| Router's cost per link | roughly 70 ms |
| 5 links at once, including a 3,000-character link, accented letters, query and fragment | All 5 arrived in the right browser |
| Switch, 8 times | Choice saved after 0.11 to 0.17 s; capsule closed after about 3.2 s; peak memory 74 MB |
| Released app, for comparison | Default changed after about 4.0 s; process ended 8.1 s; about 300 MB with Settings |
| Saved choice missing or nonsense | Links still open, in an installed browser |
| Router lost the default (Brave set as default) | Switch warns, exits with 1, choice unchanged |
| Shortcut icon after a switch | Follows the choice |
| Capsule animation (12 captured frames) | Drop, unfurl, slide with blue drop, coloured rim and text all as in the released app |
| Browser prompts with and without policy | No default prompt seen in either browser (see decision 9) |

### SPIDER (i5-7200U, 2 cores / 4 threads, 7.9 GB, Windows 11 build 26100), run by the other session with the user's approval

| Test | Result |
|---|---|
| 15 link cases | All ok |
| Router start for a link | 57 to 69 ms |
| Links through the router, browser closed (cold start of the browser) | 3.2 to 3.4 s, landed correctly |
| Links through the router, both running | 217 to 254 ms, landed correctly |
| Links straight to the browser, both running | Brave 141 to 211 ms, Chrome 101 to 342 ms |
| Router's cost per warm link | about 75 to 110 ms |
| Switch, 4 times | Choice saved after 0.18 to 0.46 s (first, cold, switch slowest); capsule closed 3.3 to 3.8 s; peak 67 MB |
| Released app on SPIDER, for comparison | Default changed after 5.0 to 5.3 s; ended about 9 s |
| Uninstall with restore to Brave | http and https back on Brave; nothing left behind |

Round 2 on SPIDER (4e57c88), both browsers running:

| Test | Result |
|---|---|
| 15 link cases; router start | All ok; 63 to 81 ms |
| Links through the router, 4 rounds | All in the right browser; 197 to 534 ms (the first slowest) |
| Switch, 4 times | Saved after 0.19 to 0.28 s; capsule closed 3.3 to 3.4 s; 67 MB |
| 5 links at once | All 5 in the right browser |
| Capsule frames, twice | Complete at every stage, nothing frozen or missing (capture at about 14 frames a second, so not a true smoothness measure) |
| Uninstall with restore to Brave | http and https back on Brave; router removed |
| Found | A bug in `Record-Capsule.ps1` (fixed), and a Settings window on screen, most likely left by the round 1 helper before decision 11. Left open in case it was the user's |

Round 3 on SPIDER (0b84c94), `-QuietBrowsers`: refused, because Windows lets only administrators write policies. Nothing was written; everything was restored. This led to `Set-QuietBrowsers.ps1` (decision 13).

Round 3b on SPIDER (17fe6c1), with the user at the PC:

| Test | Result |
|---|---|
| Install with policies | One admin prompt, approved; 11 values and keys recorded, matching the registry exactly |
| Brave and Chrome policy pages | `DefaultBrowserSettingEnabled` false, current user, status OK. Brave's existing machine policies untouched |
| Links and switches, 2 rounds plus 5 at once | All in the right browser; links 441 to 491 ms; switches saved after 0.29 to 0.67 s |
| Uninstall, admin prompt declined (twice) | Policies left in place, safely; but the router had already been unregistered while its files and shortcut stayed. **Fixed:** uninstall now undoes the policies first, so a refusal removes nothing else |
| Uninstall, approved | Policy folders exactly as before the test (Google, BraveSoftware and Mozilla removed again); router gone; Brave default |
| Full rerun on the final scripts (4259b42) | Install with prompt approved, policy pages OK, links 482 to 491 ms, switches saved after 0.26 to 0.30 s, removal back to the exact starting state |
| Install, admin prompt declined (4259b42) | Clear message, exit 1; nothing built, installed or registered; policies and default (Brave) unchanged |

### Soak on the main PC

| Test | Result |
|---|---|
| 10 rounds of a link plus a switch, then 5 links at once | All 15 links in the right browser; links 123 to 183 ms; switches saved after 0.11 to 0.16 s |
| An earlier run showed Brave links taking exactly 2 s | Caused by the test's own web server (it waited on a connection Brave opens in advance). Fixed in `Test-Router.ps1`; the rerun was clean |

Not tested: a first switch right after a restart or long idle (expected slower because the window code loads cold; SPIDER's first switches took up to 0.46 s), and links from apps other than the Windows shell (they use the same Windows mechanism as the tests).

## What a real release would still need (not started; the user decides)

- Fold the router into the installer as an option, with its own terms text (it sees every link, never records them).
- Repoint the existing taskbar pin to the router's switch, and keep the Settings-based switch as a fallback.
- Signed in-app updates for the router, as for the app.
- A Windows code-signing certificate would help: antivirus tools are wary of unsigned programs that handle every link.
