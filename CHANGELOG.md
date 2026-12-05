# Changelog

**Current build: 1.8.3** ([latest release](https://github.com/horrors73/automatic-browser-switcher/releases/latest))

## Branches

| Branch | What is in it | Build | State |
|---|---|---|---|
| `main` | The released code | 1.8.3 | Current |
| `check-every-switch` | Update check after every successful switch | 1.8.3 | Released, part of `main` |
| `faster-switch` | Settings starts during the drop; icons redrawn only when needed | 1.8.2 | Released, part of `main` |
| `compiled-prototype` | One switch written in C#, to compare memory and time | Based on 1.8.1 | Experiment, never released |

## Versions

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
