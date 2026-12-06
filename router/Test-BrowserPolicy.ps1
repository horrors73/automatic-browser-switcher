# Shows whether a browser has read its "don't ask to be default" policy, without opening any
# visible window: it starts a hidden copy of the browser with a throwaway profile and captures
# its policy page. Your own browser windows are never touched.
# EXPERIMENT - never release from this branch.
param([Parameter(Mandatory)][ValidateSet('Brave', 'Chrome', 'Edge', 'Firefox')][string]$Browser, [Parameter(Mandatory)][string]$Shot)
$ErrorActionPreference = 'Stop'
$exe = @{
    Brave   = "$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe"
    Chrome  = "$env:ProgramFiles\Google\Chrome\Application\chrome.exe"
    Edge    = "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
    Firefox = "$env:ProgramFiles\Mozilla Firefox\firefox.exe" }[$Browser]
if (-not (Test-Path $exe)) { "$Browser is not installed."; return }
$profile = Join-Path $env:TEMP "router-policy-test-$Browser-$([guid]::NewGuid().ToString('N').Substring(0, 8))"
$null = New-Item -ItemType Directory $profile

if ($Browser -eq 'Firefox') {
    # Firefox can save a picture of a page itself, without a window.
    try {
        $p = Start-Process $exe -ArgumentList '-headless', '-no-remote', '-profile', "`"$profile`"", '-screenshot', "`"$Shot`"", '--window-size=1100,900', 'about:policies' -PassThru
        $null = $p.WaitForExit(60000)
        if (Test-Path $Shot) { "saved $Shot" } else { 'Firefox did not save a picture.' }
    }
    finally { Start-Sleep 1; Remove-Item $profile -Recurse -Force -ErrorAction SilentlyContinue }
    return
}

# Chromium browsers: hidden copy, driven over its built-in developer connection.
$p = Start-Process $exe -ArgumentList '--headless=new', "--user-data-dir=`"$profile`"", '--remote-debugging-port=0', '--no-first-run', '--window-size=1100,900', 'about:blank' -PassThru
try {
    $portFile = "$profile\DevToolsActivePort"
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while (-not (Test-Path $portFile) -and $clock.Elapsed.TotalSeconds -lt 20) { Start-Sleep -Milliseconds 200 }
    $port = (Get-Content $portFile -TotalCount 1)
    $page = (Invoke-RestMethod "http://127.0.0.1:$port/json/list" -UseBasicParsing) | Where-Object type -eq 'page' | Select-Object -First 1
    $socket = New-Object Net.WebSockets.ClientWebSocket
    $socket.ConnectAsync([uri]$page.webSocketDebuggerUrl, [Threading.CancellationToken]::None).Wait()
    $script:id = 0
    function Send-Command([string]$Method, [hashtable]$Params = @{}) {
        $script:id++
        $json = @{ id = $script:id; method = $Method; params = $Params } | ConvertTo-Json -Compress -Depth 5
        $bytes = [Text.Encoding]::UTF8.GetBytes($json)
        $socket.SendAsync((New-Object ArraySegment[byte] (, $bytes)), 'Text', $true, [Threading.CancellationToken]::None).Wait()
        $buffer = New-Object byte[] 65536
        while ($true) {
            $text = New-Object Text.StringBuilder
            do {
                $result = $socket.ReceiveAsync((New-Object ArraySegment[byte] (, $buffer)), [Threading.CancellationToken]::None).Result
                $null = $text.Append([Text.Encoding]::UTF8.GetString($buffer, 0, $result.Count))
            } until ($result.EndOfMessage)
            $message = $text.ToString() | ConvertFrom-Json
            if ($message.id -eq $script:id) { return $message }
        }
    }
    $null = Send-Command 'Page.navigate' @{ url = 'chrome://policy' }
    Start-Sleep 3
    $picture = Send-Command 'Page.captureScreenshot' @{ format = 'png' }
    [IO.File]::WriteAllBytes($Shot, [Convert]::FromBase64String($picture.result.data))
    "saved $Shot"
    $socket.Dispose()
}
finally {
    Get-CimInstance Win32_Process -Filter "Name='$(Split-Path $exe -Leaf)'" | Where-Object CommandLine -like "*$profile*" |
        ForEach-Object { Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep 2
    Remove-Item $profile -Recurse -Force -ErrorAction SilentlyContinue
}
