# Sets (or with -Undo removes) the policies that stop Brave, Chrome, Edge and Firefox asking to
# be the default browser, for one Windows user. Windows normally lets only administrators write
# policies, so Install-RouterTest.ps1 runs this elevated when needed (one Windows prompt).
# The user is named by SID, so an administrator's credentials still change the right user.
# Every value and key it creates is listed in -Record; -Undo removes exactly those.
# EXPERIMENT - never release from this branch.
param([Parameter(Mandatory)][string]$Sid, [Parameter(Mandatory)][string]$Record, [switch]$Undo)
$ErrorActionPreference = 'Stop'
$root = "Registry::HKEY_USERS\$Sid\Software\Policies"
$policies = @(
    @('Google\Chrome', 'DefaultBrowserSettingEnabled', 0),
    @('BraveSoftware\Brave', 'DefaultBrowserSettingEnabled', 0),
    @('Microsoft\Edge', 'DefaultBrowserSettingEnabled', 0),
    @('Mozilla\Firefox', 'DontCheckDefaultBrowser', 1))

if ($Undo) {
    if (-not (Test-Path $Record)) { return }
    $lines = @(Get-Content $Record)
    foreach ($line in $lines) {
        $kind, $path, $name = $line -split '\|'
        if ($kind -eq 'value') {
            Remove-ItemProperty "$root\$path" -Name $name -ErrorAction SilentlyContinue
            "Removed $name from $path."
        }
    }
    # Keys this created, deepest first, and only while still empty.
    [array]::Reverse($lines)
    foreach ($line in $lines) {
        $kind, $path = $line -split '\|'
        if ($kind -ne 'key') { continue }
        $key = "$root\$path"
        if ((Test-Path $key) -and -not (Get-Item $key).Property -and -not (Get-ChildItem $key)) { Remove-Item $key }
    }
    Remove-Item $Record
    return
}

$written = New-Object Collections.ArrayList
try {
    foreach ($p in $policies) {
        $path, $name, $value = $p
        $partial = ''
        foreach ($part in $path -split '\\') {
            $partial = if ($partial) { "$partial\$part" } else { $part }
            if (-not (Test-Path "$root\$partial")) {
                $null = New-Item "$root\$partial"
                $null = $written.Add("key|$partial")
            }
        }
        if ((Get-ItemProperty "$root\$path").PSObject.Properties.Name -contains $name) {
            "$path already has $name; left as it is."
            continue
        }
        New-ItemProperty "$root\$path" -Name $name -Value $value -PropertyType DWord | Out-Null
        $null = $written.Add("value|$path|$name")
    }
}
finally {
    # Recorded even after a failure, so whatever was written can be undone.
    if ($written.Count) { Add-Content $Record $written }
}
'Brave, Chrome, Edge and Firefox stop asking to be the default once restarted.'
