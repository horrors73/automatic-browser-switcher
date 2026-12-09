<p align="center"><img src="docs/banner.svg" width="100%" alt="Switch Browser"></p>

# Changelog

<p>
  <a href="https://github.com/horrors73/automatic-browser-switcher/releases/latest"><img src="https://img.shields.io/github/v/release/horrors73/automatic-browser-switcher?label=current%20build&color=FB542B" alt="Current build"></a>
  <a href="README.md"><img src="https://img.shields.io/badge/read-README-4285F4" alt="README"></a>
</p>

<p align="center"><img src="docs/stripe.svg" width="100%" height="6" alt=""></p>

## Branches

| Branch | What is in it | Build | State |
|---|---|---|---|
| `main` | The released code | 2.0.3 | ![](https://img.shields.io/badge/current-34A853) |
| `release-2.0` | Fast switching, Light notification, Settings, What's new; browsers stop asking | 2.0.0 | ![](https://img.shields.io/badge/released-4285F4) |
| `settings-window` | The Settings window, opened from the notification | Experiment | ![](https://img.shields.io/badge/in%202.0-FBBC05) |
| `light-notification` | The Light notification and its measurements | Experiment | ![](https://img.shields.io/badge/in%202.0-FBBC05) |
| `link-router` | Fast switching (the link router) and the browser policies | Experiment | ![](https://img.shields.io/badge/in%202.0-FBBC05) |
| `check-every-switch` | Update check after every successful switch | 1.8.3 | ![](https://img.shields.io/badge/released-4285F4) |
| `faster-switch` | Settings starts during the drop; icons redrawn only when needed | 1.8.2 | ![](https://img.shields.io/badge/released-4285F4) |
| `pin-check` | Checks the real pin after each drop; a wrong spot is never kept | 2.0.3 | ![](https://img.shields.io/badge/released-4285F4) |
| `pin-memory` | Remembers the pin's spot (checked on screen each time); drop at 40 frames a second | 2.0.2 | ![](https://img.shields.io/badge/released-4285F4) |
| `icon-on-click` | Taskbar icon changes within a second of the click, with a drop effect (wobble, pop or none in Settings) | 2.0.1 | ![](https://img.shields.io/badge/released-4285F4) |
| `readme-theme` | Browser-themed README and CHANGELOG, story and disclaimer | Docs | ![](https://img.shields.io/badge/merged-4285F4) |
| `compiled-prototype` | One switch written in C#, to compare memory and time | Based on 1.8.1 | ![](https://img.shields.io/badge/experiment-EA4335) |

<p align="center"><img src="docs/stripe.svg" width="100%" height="6" alt=""></p>

## Versions

### 2.0.3 ![latest](https://img.shields.io/badge/latest-34A853)
- Fixed: the pin is found through the taskbar window directly. Searching all windows for the taskbar can fail while another window is not answering, and then the drop was skipped.
- Fixed: if the taskbar shifted during a switch (a window opening or closing moves every icon by half a button), the drop could end beside the pin, showing two lions, and that wrong spot was kept. Now, after each drop, the app checks the real pin shows the new icon at that spot; if not, the effect is removed at once and the spot is looked up again next time.

### 2.0.2
- Lighter taskbar icon effect: the pin's spot is remembered, so most switches skip the accessibility lookup (Light with the drop: 26 MB instead of 34 MB; Rich: 64 MB instead of 70 MB). Before each drop, a quick look at the screen checks the pin's icon is still there; if it moved, or there are two Switch Browser pins, it is looked up again.
- The drop is drawn at about 40 frames a second instead of 70: less work, looks the same at 24 pixels.
- The icon is done about 0.1 s sooner (0.76 to 0.89 s after the click).
- Settings and What's new show the switched-on browser's icon on their taskbar button, the same as the pin, instead of the program's fixed icon.
- Terms: they say the pin's spot and a 24 x 24 picture of its icon are kept. A manual setup asks you to accept them again.

### 2.0.1
- The taskbar icon changes within a second of the click (0.9 s measured), instead of after the notification has gone. The switch itself was already done at once.
- **Taskbar icon effect**: the new browser's icon drops onto the pin and bounces. Wobble, Pop or None in Settings, with a button to try it.
- Settings fits smaller screens: on a screen too short for it (such as 1366x768, or 1080p at 150%), the settings below the title bar scroll.
- Fixed: a second icon change in one run could fail silently.
- Terms: the effect's use of the taskbar is described under Privacy. A manual setup asks you to accept them again.

### 2.0.0
- **Fast switching.** Switch Browser becomes the default browser once, and passes each web link to Brave or Chrome. A switch takes about 0.1 s and no longer opens Windows Settings. Links are never saved or sent. Until it is set up, switching works the 1.x way.
- **Light notification**, the new default: "Switched to Chrome / Links now open in Chrome", shown in under 0.1 s. Rich (the glass capsule) and Auto are still available.
- The notification stays 5 s (or 3 or 8), waits while the pointer is over it, and opens Settings when clicked.
- **Settings**: style, position (top centre or top right), time on screen, update check, terms, privacy, What's new.
- **Browsers won't ask to be your default**: Brave, Chrome, Edge and Firefox, through their own policies. Admin permission once; removed on uninstall.
- **What's new** shows once after updating from 1.x. One **Set up** click does both: "Set default" is pressed for Switch Browser unseen (as 1.x does for the browsers), and the browser policies are set. The window then says it is set up and greys out the button; so does Settings.
- Uninstall hands the default back to the switched-on browser.
- New terms (fast switching and the policies). The setup asks you to accept them.

### 1.8.3
- Checks for an update after every successful switch, instead of at most every 30 minutes.
- Terms and README updated to say so. The setup asks you to accept the new terms.

### 1.8.2 theNewtralizer
- Faster switching: Windows Settings starts while the capsule is still falling.
- The taskbar icons are redrawn only when a browser or the app has changed.

### 1.8.1
- New icon for the setup file and the installed apps list: the lion in Chrome's colours.

### 1.8.0
- New dark setup with the switcher's icons, terms to accept and a short how-to.
- The setup recognises an existing install and a pinned button.

### 1.7.1
- Update check at most every 30 minutes instead of once a day.
- "Not now", or no answer, asks again at the next check.

### 1.7.0
- New glass notification with a sliding toggle.
- Updates must be signed.
- Fixed a switch that could hang; a stuck switch ends itself after 45 seconds.

### 1.6.1
- A test of in-app updating; behaves like 1.6.0.

### 1.6.0
- The app offers updates itself and checks the download before running it.

### 1.5.0
- The taskbar icon shows which browser is the default.

### 1.4.0
- An existing taskbar icon is pointed at the new install. The ZIP download ended.

### 1.3.0
- The EXE and ZIP install to the same folder.

### 1.2.0
- Settings stays invisible while switching; a banner shows progress.

### 1.1.0
- Added the setup EXE.

### 1.0.1
- Updated README.

### 1.0.0
- First release.
