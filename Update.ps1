# Offers a newer release after a switch. Nothing is downloaded or installed unless
# the user presses Update. At most one check every 30 minutes. A download is run
# only if it is signed with one of the keys in update-keys.json.

$UpdateRepo = 'horrors73/automatic-browser-switcher'
$UpdateAsset = 'AutomaticBrowserSwitcher-Setup.exe'

# The version of the installed copy, or nothing when the script runs from somewhere else.
function Get-InstalledVersion {
    $key = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}_is1'
    $entry = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
    if ($entry -and $entry.InstallLocation.TrimEnd('\') -eq $PSScriptRoot) { [version]$entry.DisplayVersion }
}

# True if the signature over this version and file fingerprint is from one of our keys.
function Test-ReleaseSignature([version]$Version, [string]$Sha256, [string]$Signature) {
    $message = [Text.Encoding]::UTF8.GetBytes("AutomaticBrowserSwitcher`n$Version`n$($Sha256.ToLower())")
    try { $bytes = [Convert]::FromBase64String($Signature.Trim()) } catch { return $false }
    foreach ($key in (Get-Content "$PSScriptRoot\update-keys.json" -Raw | ConvertFrom-Json)) {
        $parts = New-Object Security.Cryptography.RSAParameters
        $parts.Modulus = [Convert]::FromBase64String($key.modulus)
        $parts.Exponent = [Convert]::FromBase64String($key.exponent)
        $rsa = New-Object Security.Cryptography.RSACng
        try {
            $rsa.ImportParameters($parts)
            if ($rsa.VerifyData($message, $bytes, [Security.Cryptography.HashAlgorithmName]::SHA256,
                    [Security.Cryptography.RSASignaturePadding]::Pkcs1)) { return $true }
        }
        finally { $rsa.Dispose() }
    }
    $false
}

# The latest release on GitHub, with the SHA-256 that GitHub publishes for the setup file.
function Get-LatestRelease {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $release = Invoke-RestMethod "https://api.github.com/repos/$UpdateRepo/releases/latest" -TimeoutSec 5 -Headers @{ 'User-Agent' = 'AutomaticBrowserSwitcher' }
    $asset = $release.assets | Where-Object name -eq $UpdateAsset | Select-Object -First 1
    # Offer only a download from this repository that can be checked.
    if (-not $asset -or $asset.digest -notmatch '^sha256:[0-9a-f]{64}$') { return }
    $signature = $release.assets | Where-Object name -eq "$UpdateAsset.sig" | Select-Object -First 1
    if (-not $signature) { return }
    foreach ($url in $asset.browser_download_url, $signature.browser_download_url) {
        if (-not $url.StartsWith("https://github.com/$UpdateRepo/releases/download/")) { return }
    }
    [pscustomobject]@{
        Version = [version]$release.tag_name.TrimStart('v')
        Url     = $asset.browser_download_url
        Sha256  = $asset.digest.Substring(7)
        SignatureUrl = $signature.browser_download_url
    }
}

. "$PSScriptRoot\Banner.ps1"

# Downloads the setup file, checks it and runs it without any windows of its own.
function Install-Release($Window, $Release) {
    $folder = Join-Path $env:TEMP ('AutomaticBrowserSwitcher-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory $folder
    try {
        $setup = Join-Path $folder $UpdateAsset
        $client = New-Object Net.WebClient
        $client.Headers['User-Agent'] = 'AutomaticBrowserSwitcher'
        $download = $client.DownloadFileTaskAsync([uri]$Release.Url, $setup)
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while (-not $download.IsCompleted) {
            if ($clock.Elapsed.TotalSeconds -gt 120) { $client.CancelAsync(); throw 'The download took too long.' }
            Wait-Card $Window
        }
        if ($download.IsFaulted -or $download.IsCanceled) { throw 'The download failed.' }
        if ((Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash -ne $Release.Sha256) {
            throw 'The downloaded file did not match the published one, so it was not run.'
        }
        try { $signature = $client.DownloadString([uri]$Release.SignatureUrl) }
        catch { throw 'The signature could not be downloaded, so nothing was run.' }
        if (-not (Test-ReleaseSignature $Release.Version $Release.Sha256 $signature)) {
            throw 'The update is not signed with the expected key, so it was not run.'
        }
        Set-Card $Window 'Installing' 'Your pin stays put' busy
        $process = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru
        $null = $process.Handle   # keeps the exit code readable
        while (-not $process.HasExited) { Wait-Card $Window 200 }
        if ($process.ExitCode -ne 0) { throw "Setup ended with code $($process.ExitCode)." }
    }
    finally { Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue }
}

# $SwitchLock is the switcher's mutex: if another switch starts, the question goes away.
function Invoke-UpdateCheck($SwitchLock, [int]$AskSeconds = 20) {
    $current = Get-InstalledVersion
    if (-not $current) { return }

    $folder = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
    # The time of the last check. Anything unreadable, or a time in the future (the clock
    # was changed), does not hold back the next check.
    $stamp = "$folder\last-update-check.txt"
    $now = [datetime]::UtcNow
    $last = [datetime]::MinValue
    if ((Test-Path $stamp) -and [datetime]::TryParseExact([string](Get-Content $stamp -TotalCount 1), 'o',
            [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind, [ref]$last)) {
        $minutes = ($now - $last).TotalMinutes
        if ($minutes -ge 0 -and $minutes -lt 30) { return }
    }
    $null = New-Item -ItemType Directory -Force $folder
    Set-Content $stamp $now.ToString('o')

    $release = Get-LatestRelease
    if (-not $release -or $release.Version -le $current) { return }

    $window = New-Card 'Switch Browser Update'
    $default = if ((Get-ItemProperty 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId' -ErrorAction SilentlyContinue).ProgId -like 'Brave*') { 'brave' } else { 'chrome' }
    try { Set-CardLogo $window "$folder\default-is-$default.ico" } catch { }
    Set-Card $window "Update $($release.Version)" "You have $current" ask
    $choice = @{ Value = '' }
    $window.FindName('Install').Add_Click({ $choice.Value = 'install' }.GetNewClosure())
    $window.FindName('Later').Add_Click({ $choice.Value = 'later' }.GetNewClosure())
    Show-Card $window
    try {
        # Unanswered, the question goes away by itself, unless the pointer is on it.
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while (-not $choice.Value -and $window.IsVisible) {
            Wait-Card $window 100
            if ($window.IsMouseOver) { $clock.Restart() }
            if ($clock.Elapsed.TotalSeconds -ge $AskSeconds) { return }
            if ($SwitchLock) {
                if (-not $SwitchLock.WaitOne(0)) { return }
                $SwitchLock.ReleaseMutex()
            }
        }
        if ($choice.Value -ne 'install') { return }

        try {
            Set-Card $window 'Downloading' "Version $($release.Version)" busy
            Install-Release $window $release
            Set-Card $window "Updated to $($release.Version)" 'Ready to switch' done
            Wait-Card $window 3000
        }
        catch {
            # The failure card stays until it is clicked. The switch itself already worked.
            Set-Card $window 'Update failed' "$($_.Exception.Message) Click to close." fail
            $choice.Value = ''
            $window.Add_MouseLeftButtonUp({ $choice.Value = 'dismissed' }.GetNewClosure())
            while (-not $choice.Value -and $window.IsVisible) { Wait-Card $window 100 }
        }
    }
    finally { Close-Card $window }
}
