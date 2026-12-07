# Light notification: tests and decisions

**EXPERIMENT on branch `light-notification`, made from `link-router`. Never release from this branch.**

## What it is

A second notification style for the router's switch. It's the same capsule (glass, coloured rim, icon, text) plus a gear button, shown at the top right for 5 s. The countdown pauses while the pointer is over it. It never takes the keyboard focus. Clicking the gear reports "gear" (the Settings window doesn't exist yet), and clicking elsewhere closes it early.

How it works:

- **No WPF.** A plain Windows layered window is used, so none of the display framework the Rich capsule needs is loaded.
- **Drawn once and saved.** The picture is drawn the first time with System.Drawing and saved to `%LOCALAPPDATA%\AutomaticBrowserSwitcherRouterTest\pictures` (about 94 KB each). Later switches load the saved pixels, so the drawing library isn't loaded at all. A changed text, icon, screen scale or look draws it again.
- **Nothing redrawn while moving.** Only the window's position and transparency change (200 ms in, 180 ms out).

Commands:
- `SwitchRouter.exe --toggle-light` switches, with the Light notification.
- `--preview-light` and `--preview-rich` show a notification without switching; they're for measuring.
- `router\Test-Notify.ps1` measures both styles and checks the clicks.

## Decisions

| # | Decision | Why |
|---|---|---|
| 1 | Plain Windows layered window, not WPF | WPF alone is most of Rich's 41 to 55 MB |
| 2 | Save the drawn pictures and reuse them | Drawing loads System.Drawing (about 5 MB); a saved picture needs none of it |
| 3 | Build the router as 32-bit, reading the 64-bit registry explicitly | The smallest .NET program owns 6.2 MB as 32-bit against 9 MB as 64-bit. Measured: Light owns 11 MB in 32-bit against 17 MB in 64-bit, and Rich 41 MB against 55 MB. Link checks are unchanged (15 of 15) |
| 4 | Gear on the right, icon on the left, always | The gear stays in one place; Rich moves its icon with the direction |
| 5 | Countdown pauses under the pointer; never takes focus | So the gear can be clicked calmly without interrupting typing |

## Results, main PC (i5-9500, 6 cores, 100% scale), 5 rounds each, round 1 left out of averages

| | Rich (WPF) | Light |
|---|---|---|
| Visible after launch | 275 ms (cold 361 ms) | **67 ms** (cold 61 ms) |
| Peak memory, total | 57 MB | **17 MB** |
| Its own memory | 41 MB | **11 MB** |
| CPU used | about 620 ms over about 3 s | about 80 ms over 5 s |
| Worst gap between frames while moving | 36 to 45 ms (drops frames) | **16.6 to 17.1 ms** (smooth at 60 Hz) |
| Real switch (`--toggle-light`) | | choice saved after 46 to 57 ms; visible after 57 to 108 ms |
| Click on gear / elsewhere | | reported as gear / closes; both close within 0.3 s |

Before the saved pictures and the 32-bit build, Light was 26 MB total and 17 to 18 MB its own.

## Results, SPIDER (i5-7200U, 2 cores / 4 threads, 1366x768), 5 rounds each, round 1 left out of averages

| | Rich (WPF) | Light |
|---|---|---|
| Visible after launch | 424 ms (cold 1,462 ms) | **119 ms** (cold 341 ms, which includes drawing and saving the pictures) |
| Peak memory, total | 51 MB | **17 MB** |
| Its own memory | 46 MB | **11 MB** |
| CPU used | about 1,150 ms | about 140 ms |
| Worst gap between frames while moving | 47 to 65 ms (cold 88 ms) | **18 to 25 ms** (at most one late frame) |
| Click on gear / elsewhere | | correct; both close within 0.3 s |
| 32-bit link checks | | 15 of 15 correct; start-up 81 to 125 ms |

Look at 1366x768: the text fits with room to spare and the icon is clear. The gear is readable but small and faint. Over a maximised window it hides the minimise and maximise buttons for the 5 s; the close button stays just visible. Nothing was left on SPIDER.

## Open points

- Screen readers don't read the Light card yet.
- Fixed (look light-2): the gear is larger (18 px), white, on a soft round button that brightens under the pointer; the card now sits just below a maximised window's title bar (measured from Windows' own title-bar size), so minimise, maximise and close stay clear. Main PC after the change: visible 62 ms, own 11 MB, worst gap 16.8 ms, clicks ok.

- SPIDER after the fixes (326c50b): minimise, maximise and close all clear; gear easy to see; the card now covers the right end of the toolbar (end of the address bar, toolbar and menu buttons) for the 5 s. Light visible 114 ms (cold 213 ms), own 11 MB, worst gap 19 ms; Rich 430 ms, own 46 MB, worst gap 64 ms. Clicks ok.
- Position is now a setting for both styles (`settings.txt`, set with `router\Set-NotifySettings.ps1`): top centre (default; Light drops down) or top right (Light slides in), both just below a maximised window's title bar. Both styles stay 5 s. `--toggle` uses the chosen style (default Light). Rich has no gear yet.
