# Tests the experimental link router. EXPERIMENT - never release from this branch.
#   Safe (default): checks which links are accepted or refused and times the router's
#   start, without opening any browser or changing anything.
#   -Live: needs the router installed and chosen as the default browser. Opens three
#   example.com tabs and switches four times (ends on the browser it started with).
param([switch]$Live, [switch]$Baseline, [int]$Rounds = 4, [string]$Exe = "$env:LOCALAPPDATA\Programs\AutomaticBrowserSwitcherRouterTest\SwitchRouter.exe")
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $Exe)) { $Exe = Join-Path (Split-Path $PSScriptRoot) 'dist\SwitchRouter.exe' }
if (-not (Test-Path $Exe)) { throw 'Build the router first (router\build.ps1).' }
"router: $Exe"

function Invoke-Router([string]$Arguments) {
    $start = New-Object Diagnostics.ProcessStartInfo($Exe, $Arguments)
    $start.UseShellExecute = $false
    $start.RedirectStandardOutput = $true
    $p = [Diagnostics.Process]::Start($start)
    $text = $p.StandardOutput.ReadToEnd().Trim()
    $p.WaitForExit()
    [pscustomobject]@{ Code = $p.ExitCode; Text = $text }
}

"--- which links are opened (nothing is opened in this part)"
$cases = @(
    @('https://example.com', $true),
    @('http://example.com/a?b=c&d=e#top', $true),
    @('HTTPS://EXAMPLE.COM/Path', $true),
    @('https://example.com/path with space', $true),
    @('https://example.com/"quoted"', $true),
    @('https://example.com --incognito', $false),
    @('javascript:alert(1)', $false),
    @('file:///C:/Windows/win.ini', $false),
    @('--disable-web-security', $false),
    @('-- https://example.com', $false),
    @('chrome://settings', $false),
    @('ms-settings:', $false),
    @('ftp://example.com', $false),
    @('https:', $false),
    @('', $false))
$wrong = 0
foreach ($case in $cases) {
    $r = Invoke-Router "--dry-run $($case[0])"
    $opened = $r.Code -eq 0
    if ($opened -ne $case[1]) { $wrong++ }
    "{0,-5} {1,-40} {2}" -f $(if ($opened -eq $case[1]) { 'ok' } else { 'WRONG' }), "[$($case[0])]", $r.Text
}
"cases wrong: $wrong"
"note: a space right after the address is not a valid link, so it is refused. Even if it were passed on, --single-argument makes the browser read everything after it as one link, never as an option."

"--- router start-up time for a link (dry run, 20 times)"
$times = foreach ($i in 1..20) { $c = [Diagnostics.Stopwatch]::StartNew(); $null = Invoke-Router '--dry-run https://example.com'; $c.Elapsed.TotalMilliseconds }
$s = $times | Measure-Object -Average -Minimum -Maximum
"average {0:n0} ms, fastest {1:n0} ms, slowest {2:n0} ms" -f $s.Average, $s.Minimum, $s.Maximum

"--- status"
(Invoke-Router '--status').Text

if (-not $Live -and -not $Baseline) { 'Safe checks done. Run with -Live after installing the router and choosing it as the default.'; return }

$key = 'HKCU:\SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoiceLatest\ProgId'
$routerId = 'AutomaticBrowserSwitcherRouterTest.Link'
$choice = "$env:LOCALAPPDATA\AutomaticBrowserSwitcherRouterTest\choice.txt"
function Get-Default { (Get-ItemProperty $key -ErrorAction SilentlyContinue).ProgId }

# A tiny web server on this PC: it records which browser asks for each test page, and when.
# Brave and Chrome name themselves in the Sec-CH-UA header.
$server = New-Object Net.Sockets.TcpListener([Net.IPAddress]::Loopback, 0)
$server.Start()
$port = $server.LocalEndpoint.Port
# Browsers open connections in advance and send the request later, so every open
# connection is watched and answered when its request arrives.
$script:open = New-Object Collections.ArrayList
function Wait-Page([string]$Id, [double]$Seconds = 15) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    while ($clock.Elapsed.TotalSeconds -lt $Seconds) {
        while ($server.Pending()) { $null = $script:open.Add($server.AcceptTcpClient()) }
        $client = $script:open | Where-Object { $_.Available -gt 0 } | Select-Object -First 1
        if (-not $client) { Start-Sleep -Milliseconds 2; continue }
        $script:open.Remove($client)
        try {
            $client.ReceiveTimeout = 2000
            $stream = $client.GetStream()
            $reader = New-Object IO.StreamReader($stream)
            $first = $reader.ReadLine(); $headers = @{}
            while ($line = $reader.ReadLine()) { $name, $value = $line -split ':\s*', 2; $headers[$name.ToLower()] = $value }
            $body = "<title>router test $Id</title>router test page $Id - you can close this tab"
            $status = if ($first -like '*/router-test/*') { '200 OK' } else { '404 Not Found' }
            $bytes = [Text.Encoding]::ASCII.GetBytes("HTTP/1.1 $status`r`nContent-Type: text/html`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n$body")
            $stream.Write($bytes, 0, $bytes.Length)
            if ($status -eq '200 OK') {
                $ua = [string]$headers['sec-ch-ua']
                $browser = if ($ua -match 'Brave') { 'Brave' } elseif ($ua -match 'Google Chrome') { 'Google Chrome' } else { "other ($ua)" }
                # Every test page is recorded, so pages that arrive out of order are not lost.
                $hit = [pscustomobject]@{ Browser = $browser; Seconds = $clock.Elapsed.TotalSeconds; Path = ($first -split ' ')[1] }
                $script:seen += $hit
                if ($first -like "*/router-test/$Id*") { return $hit }
            }
        }
        catch { }
        finally { $client.Close() }
    }
    [pscustomobject]@{ Browser = 'none (timed out)'; Seconds = $clock.Elapsed.TotalSeconds }
}
function Get-Running { "brave:$(@(Get-Process brave -ErrorAction SilentlyContinue).Count -gt 0) chrome:$(@(Get-Process chrome -ErrorAction SilentlyContinue).Count -gt 0)" }
$stamp = [datetime]::Now.ToString('HHmmss')
$script:seen = @()
'Test pages open as new tabs in your browsers; you can close them afterwards.'

try {
    if ($Baseline) {
        $default = Get-Default
        if ($default -eq $routerId) { throw 'For the baseline, make Brave or Chrome the default first.' }
        "--- baseline: links straight to $default, $Rounds times (opens test tabs)"
        foreach ($i in 1..$Rounds) {
            $id = "$stamp-base-$i"
            Start-Process "http://localhost:$port/router-test/$id"
            $hit = Wait-Page $id
            "link {0}: page requested by {1} after {2:n0} ms   running before: {3}" -f $i, $hit.Browser, ($hit.Seconds * 1000), (Get-Running)
            Start-Sleep 2
        }
        return
    }

    if ((Get-Default) -ne $routerId) { throw "The router is not the default browser (default is $(Get-Default)). Run Install-RouterTest.ps1 -MakeDefault." }
    "--- links and switches, $Rounds rounds (opens test tabs)"
    $wrong = 0
    foreach ($i in 1..$Rounds) {
        $expected = Get-Content $choice
        $running = Get-Running
        $id = "$stamp-$i"
        $c = [Diagnostics.Stopwatch]::StartNew()
        Start-Process "http://localhost:$port/router-test/$id"
        $hit = Wait-Page $id
        if ($hit.Browser -ne $expected) { $wrong++ }
        "link {0}: expected {1,-13} page requested by {2,-13} after {3,5:n0} ms   running before: {4}  {5}" -f $i, $expected, $hit.Browser, ($hit.Seconds * 1000), $running, $(if ($hit.Browser -eq $expected) { 'ok' } else { 'WRONG' })
        Start-Sleep 1

        $trace = "$env:TEMP\router-trace.txt"
        Remove-Item $trace -ErrorAction SilentlyContinue
        $env:ROUTER_TRACE = $trace
        $begin = [datetime]::UtcNow.Ticks
        $c.Restart()
        $p = Start-Process $Exe -ArgumentList '--toggle' -PassThru
        $null = $p.Handle; $peak = 0
        while (-not $p.HasExited -and $c.Elapsed.TotalSeconds -lt 20) { try { $p.Refresh(); $peak = [math]::Max($peak, $p.WorkingSet64) } catch {}; Start-Sleep -Milliseconds 20 }
        Remove-Item Env:\ROUTER_TRACE
        $at = @{}; foreach ($line in Get-Content $trace -ErrorAction SilentlyContinue) { $parts = $line -split ' '; $at[$parts[0]] = ([long]$parts[-1] - $begin) / 1e7 }
        $now = Get-Content $choice
        $label = if ($i -eq 1) { '  (first switch of this run)' } else { '' }
        "switch {0}: {1} -> {2}  switched after {3:n2} s, notification closed {4:n2} s, ended {5:n2} s, peak memory {6:n0} MB, exit {7}{8}" -f $i, $expected, $now, $at.switched, $at.done, $c.Elapsed.TotalSeconds, ($peak / 1MB), $p.ExitCode, $label
        if ($now -eq $expected) { throw 'the switch did not change the choice; stopping' }
        Start-Sleep 1
    }
    "--- 5 links at once: plain, very long, non-English characters, query and fragment, plain"
    $expected = Get-Content $choice
    $ids = 1..5 | ForEach-Object { "$stamp-burst-$_" }
    $urls = @(
        "http://localhost:$port/router-test/$($ids[0])",
        "http://localhost:$port/router-test/$($ids[1])?q=$('a' * 3000)",
        "http://localhost:$port/router-test/$($ids[2])/caf$([char]0xE9)-$([char]0xFC)ber",
        "http://localhost:$port/router-test/$($ids[3])?a=1&b=2#part",
        "http://localhost:$port/router-test/$($ids[4])")
    $script:seen = @()
    foreach ($u in $urls) { Start-Process $u }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    function Get-Missing { @($ids | Where-Object { $id = $_; -not ($script:seen | Where-Object { $_.Path -like "*/$id*" }) }) }
    while ($clock.Elapsed.TotalSeconds -lt 20 -and (Get-Missing).Count) { $null = Wait-Page 'nothing-in-particular' 0.5 }
    foreach ($id in $ids) {
        $hit = $script:seen | Where-Object { $_.Path -like "*/$id*" } | Select-Object -First 1
        $ok = $hit -and $hit.Browser -eq $expected
        if (-not $ok) { $wrong++ }
        $result = if (-not $hit) { 'NEVER ARRIVED' } elseif ($ok) { "requested by $($hit.Browser) ok" } else { "requested by $($hit.Browser) WRONG" }
        "burst {0}: {1}" -f $id.Split('-')[-1], $result
    }
    "links that landed in the wrong browser or never arrived: $wrong"
    "Windows default is still the router: $((Get-Default) -eq $routerId)"
}
finally { $script:open | ForEach-Object { $_.Close() }; $server.Stop() }