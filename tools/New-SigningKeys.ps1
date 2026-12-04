#requires -Version 7
# Creates the two update signing keys (run once, yourself, in your own PowerShell window).
#
#   BrowserSwitcher-main-signing.key    used for each release. Keep it in your password manager.
#   BrowserSwitcher-backup-signing.key  only if the main key is lost or stolen. Keep it on an offline USB stick.
#
# The private keys are written outside the project. Only the public halves go into
# update-keys.json, which ships with the app and is safe to publish.
param(
    [string]$KeyFolder = "$env:USERPROFILE\AutomaticBrowserSwitcher-keys",
    [string]$PublicFile = "$PSScriptRoot\..\update-keys.json",
    [securestring]$MainPassphrase,
    [securestring]$BackupPassphrase
)
$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\KeyHelper.ps1"

$project = [IO.Path]::GetFullPath("$PSScriptRoot\..")
if ([IO.Path]::GetFullPath($KeyFolder).StartsWith($project, 'OrdinalIgnoreCase')) { throw 'Keep the private keys outside the project folder.' }
if ((Test-Path "$KeyFolder\BrowserSwitcher-main-signing.key") -or (Test-Path "$KeyFolder\BrowserSwitcher-backup-signing.key")) {
    throw "Keys already exist in $KeyFolder. Move them away first; they are not overwritten."
}

function Read-NewPassphrase([string]$Name) {
    while ($true) {
        $first = Read-Host "Passphrase for the $Name key (12 characters or more)" -AsSecureString
        if ((ConvertTo-Plain $first).Length -lt 12) { Write-Host 'Too short.'; continue }
        $second = Read-Host 'Type it again' -AsSecureString
        if ((ConvertTo-Plain $first) -ceq (ConvertTo-Plain $second)) { return $first }
        Write-Host 'The two did not match.'
    }
}
if (-not $MainPassphrase) { $MainPassphrase = Read-NewPassphrase 'main' }
if (-not $BackupPassphrase) { $BackupPassphrase = Read-NewPassphrase 'backup' }

$null = New-Item -ItemType Directory -Force $KeyFolder
$public = foreach ($entry in @(@('main', $MainPassphrase), @('backup', $BackupPassphrase))) {
    $rsa = [Security.Cryptography.RSA]::Create(3072)
    [IO.File]::WriteAllBytes("$KeyFolder\BrowserSwitcher-$($entry[0])-signing.key", [SigningKey]::Export($rsa, (ConvertTo-Plain $entry[1])))
    $parts = $rsa.ExportParameters($false)
    [ordered]@{ name = $entry[0]; modulus = [Convert]::ToBase64String($parts.Modulus); exponent = [Convert]::ToBase64String($parts.Exponent) }
    $rsa.Dispose()
}
ConvertTo-Json @($public) | Set-Content $PublicFile

Write-Host ''
Write-Host "Private keys: $KeyFolder"
Write-Host "Public keys:  $([IO.Path]::GetFullPath($PublicFile))"
Write-Host ''
Write-Host 'Now:'
Write-Host '  1. Save BrowserSwitcher-main-signing.key and its passphrase in your password manager.'
Write-Host '  2. Copy BrowserSwitcher-backup-signing.key to a USB stick, then delete it from this PC.'
Write-Host '  3. Never put either .key file in the project, in cloud storage or in a message.'
