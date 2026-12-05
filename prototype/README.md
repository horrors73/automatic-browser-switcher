# compiled-prototype

**An experiment, never released. Do not distribute it.** Based on 1.8.1; the current release is on `main`.

One browser switch written in C# with the same notification, to compare with the PowerShell app. It really switches your default browser. It does not update the taskbar icon, check for updates or record where it got stuck.

Build with `prototype\build.ps1`; the program is written to `dist\SwitchProto.exe`.

Measured against 1.8.1 on the development PC, averages of four switches each:

| | 1.8.1 | Prototype |
|---|---|---|
| Default changed | 4.7 s | 4.0 s |
| Finished | 8.4 s | 6.9 s |
| App's peak memory | 172 MB | 90 MB |
| App and Settings together | about 305 MB | about 235 MB |

Decision: not worth a rewrite for now. Version 1.8.2 made the PowerShell app change the default in about 3.9 s.
