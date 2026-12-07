# Settings window: tests and decisions

**EXPERIMENT on branch `settings-window`, made from `light-notification`. Never release from this branch.**

Opened from the gear on either notification, or from the Start menu shortcut "Switch Browser settings (router test)" (`SwitchRouter.exe --settings`). It follows the approved preview. Changes apply at once.

| Setting | What it does |
|---|---|
| Style | Auto / Rich / Light saved in `settings.txt`. Auto uses Light when Windows animations are off or battery saver is on, otherwise Rich. **Windows** (Windows' own card) is shown but greyed out: not built yet |
| Position | Top centre / Top right, both below a maximised window's title bar |
| Stays on screen | 3 / 5 / 8 s, for both styles |
| Try it | Shows the chosen notification without switching |
| Fast switching | Shows whether the router is the default. Switching it on or off opens Windows Settings at the right page (only Settings can change the default browser); the state updates when you come back |
| Stop browsers asking to be default | The same policies as `Set-QuietBrowsers.ps1`, same record file. Asks for admin only when Windows requires it |
| Check now | Asks GitHub for the latest release number and compares it with the installed app |
| Terms / Privacy / Release notes | The installed app's TERMS.txt, a privacy note, the CHANGELOG on GitHub |

## Decisions

| # | Decision | Why |
|---|---|---|
| 1 | WPF for the Settings window | Opened rarely, with real controls; about 45 MB of its own only while open, freed on close |
| 2 | Opened in its own process | The notification ends and frees its memory straight away |
| 3 | Settings comes to the front when it opens | Windows otherwise keeps a newly started window behind the one in use |
| 4 | On/off switches react to Checked/Unchecked, not Click | So keyboard and accessibility tools work, not only the mouse |
| 5 | Rich's gear is a real button with the name "Settings", at the end the icon doesn't land on | Screen readers and tests can use it; it never overlaps the moving icon |
| 6 | "Windows" style greyed out, not hidden | Matches the approved preview; it's next to build |

## Tests, main PC (`router\Test-Settings.ps1`, nothing switched, mouse never moved)

All 15 checks ok:
- Opens in about 350 ms (1.4 s on the first run). 64 MB in all, 45 MB of its own, while open.
- All 8 choices are saved the moment they're picked, and "Windows" is greyed out.
- Check now answers "Up to date: 1.8.3 is the latest." in about 1 s.
- "Stop browsers asking to be default" turned off and on again (`-Policies`): the Brave policy was removed, then restored, with the record kept.
- The Close button works.
- The gear on Light closes the card in 0.4 s and opens Settings; the gear on Rich does the same in 0.8 s.

The 15 link cases are unchanged, at a 46 ms start.

## Open points

- The Windows-card style.
- A "Settings" entry when you right-click the taskbar pin (a jump list).
- The Close button was announced as the symbol, and the two switches had no spoken name at all (found on SPIDER). **Fixed:** they're now announced as "Close", "Fast switching" and "Stop browsers asking to be default". All 15 checks still pass on the main PC.

## Tests, SPIDER (i5-7200U, 1366x768), e941075, without -Policies

All 15 checks ok:
- Opens in 1.97 s (cold); 58 MB in all, 50 MB of its own.
- All 8 choices saved; "Windows" greyed out.
- Check now answered in 1.8 s.
- Close works; the Light gear closes in 0.6 s and the Rich gear in 1.0 s, and both open Settings.
- The window comes to the front and fits the 720 px work area with 33 px to spare.
- No text is cut off. Fast switching and browser prompts correctly show Off, since the router isn't the default there.
- Nothing was left behind.

## Changes after the user's test

- Top centre is now as high as the app's own notification: the capsule sits 8 px below the top of the screen area, for both styles. Top right stays below a maximised window's title bar, so the window buttons are never covered.
- The gear has no circle on either style. It's light grey, and white under the pointer (Light look key light-3).
- New wording: "Switched to Chrome" / "Links now open in Chrome" (Rich first shows "Switching to Chrome" / "One moment"). "No Settings needed" is gone.
- A click anywhere on either notification opens Settings, not just the gear. The pointer becomes a hand over the card, and on Light the gear lights up.
- Hovering pauses the countdown on both styles. Light already paused; Rich now does too.
- Test-Settings has a new check, "Click on the light notification". Rich can't be clicked by a posted message because WPF reads the real mouse, so it's checked by hand. Main PC: all checks ok, and 15 of 15 link cases.
