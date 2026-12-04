#requires -Version 7
# Signs the built setup file (run yourself; it asks for your passphrase).
# Writes <setup>.sig next to it. Upload both files to the GitHub release.
param(
    [string]$Key = "$env:USERPROFILE\AutomaticBrowserSwitcher-keys\BrowserSwitcher-main-signing.key",
    [string]$Setup = "$PSScriptRoot\..\dist\AutomaticBrowserSwitcher-Setup.exe",
    [string]$PublicFile = "$PSScriptRoot\..\update-keys.json",
    [string]$Version,
    [securestring]$Passphrase,
    # Written by Save-Passphrase.ps1; used instead of asking.
    [string]$Store = "$Key.passphrase"
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\KeyHelper.ps1"

if (-not $Version) {
    $match = Select-String -Path "$PSScriptRoot\..\installer.iss" -Pattern '#define AppVer "([\d.]+)"'
    if (-not $match) { throw 'No version found in installer.iss.' }
    $Version = $match.Matches[0].Groups[1].Value
}
if (-not (Test-Path $Key)) { throw "No key at $Key. Fetch it from your password manager, or pass -Key." }
if (-not $Passphrase -and (Test-Path $Store)) { $Passphrase = Get-Content $Store -TotalCount 1 | ConvertTo-SecureString }
if (-not $Passphrase) { $Passphrase = Read-Host "Passphrase for $(Split-Path $Key -Leaf)" -AsSecureString }

$message = Get-SignedMessage $Version (Get-FileHash $Setup -Algorithm SHA256).Hash
try { $rsa = [SigningKey]::Import([IO.File]::ReadAllBytes($Key), (ConvertTo-Plain $Passphrase)) }
catch { throw 'Could not open the key. Check the passphrase.' }
$signature = $rsa.SignData($message, [Security.Cryptography.HashAlgorithmName]::SHA256, [Security.Cryptography.RSASignaturePadding]::Pkcs1)

# The app will check against these public keys, so check the same way before publishing.
$parts = $rsa.ExportParameters($false)
$modulus = [Convert]::ToBase64String($parts.Modulus)
if (-not ((Get-Content $PublicFile -Raw | ConvertFrom-Json) | Where-Object modulus -ceq $modulus)) {
    throw 'This key is not one of the keys in update-keys.json, so the app would refuse the update.'
}
Set-Content "$Setup.sig" ([Convert]::ToBase64String($signature))
$rsa.Dispose()
Write-Host "Signed version $Version -> $([IO.Path]::GetFullPath("$Setup.sig"))"
