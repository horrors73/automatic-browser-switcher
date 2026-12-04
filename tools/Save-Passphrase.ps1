#requires -Version 7
# Saves the passphrase of your signing key on this PC, so that signing does not ask for it.
# Copy the passphrase (from wherever you keep it), then run this and press Enter: nothing
# has to be typed or pasted, and nothing is shown.
#
# It is stored encrypted by Windows (DPAPI): only your Windows account on this PC can read
# it. Any program running as you could, so the passphrase no longer protects the key file
# from such a program. It still protects copies of the key file kept elsewhere.
# To stop using it, delete the .passphrase file.
param(
    [string]$Key = "$env:USERPROFILE\AutomaticBrowserSwitcher-keys\BrowserSwitcher-main-signing.key",
    [string]$Store = "$Key.passphrase",
    [scriptblock]$ReadText
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\KeyHelper.ps1"
if (-not (Test-Path $Key)) { throw "No key at $Key." }

$fromClipboard = -not $ReadText
if ($fromClipboard) {
    $null = Read-Host 'Copy the passphrase of the main key (select it, Ctrl+C), then press Enter here'
    $ReadText = { Get-Clipboard -Raw }
}
$text = ([string](& $ReadText)).Trim()
if (-not $text) { throw 'Nothing was copied. Run this again.' }

try { [SigningKey]::Import([IO.File]::ReadAllBytes($Key), $text).Dispose() }
catch { throw 'What you copied does not open the key. Copy only the passphrase and run this again.' }

ConvertTo-SecureString $text -AsPlainText -Force | ConvertFrom-SecureString | Set-Content $Store
if ($fromClipboard) { Set-Clipboard -Value ' ' }
Write-Host "Saved. Signing will no longer ask for the passphrase."
Write-Host 'Delete the text file that holds it once you have it somewhere safe, such as a password manager or on paper.'
