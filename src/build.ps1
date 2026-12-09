# Builds SwitchBrowser.exe into dist\ with the C# compiler that comes with Windows.
# Run before ISCC.exe installer.iss (the setup includes the program).
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$out = "$root\dist"
$null = New-Item -ItemType Directory -Force $out

# The program's version must be the setup's.
$setupVersion = [regex]::Match((Get-Content "$root\installer.iss" -Raw), '#define AppVer "([\d.]+)"').Groups[1].Value
$programVersion = [regex]::Match((Get-Content "$PSScriptRoot\SwitchBrowser.cs" -Raw), 'Version = "([\d.]+)"').Groups[1].Value
if ($setupVersion -ne $programVersion) { throw "installer.iss says $setupVersion but SwitchBrowser.cs says $programVersion." }

# The Rich notification is the app's capsule: its XAML is lifted out of Banner.ps1.
$banner = Get-Content "$root\Banner.ps1" -Raw
$match = [regex]::Match($banner, "(?s)\[xml\]\`$xaml = @'\r?\n(.*?)\r?\n'@")
if (-not $match.Success) { throw 'The card XAML was not found in Banner.ps1.' }
Set-Content "$out\card.xaml" $match.Groups[1].Value -Encoding UTF8

$framework = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319"
$references = @('PresentationFramework', 'PresentationCore', 'WindowsBase', 'UIAutomationClient', 'UIAutomationTypes' |
    ForEach-Object { "/reference:$framework\WPF\$_.dll" }) + "/reference:$framework\System.Xaml.dll" + "/reference:$framework\System.Drawing.dll"
# 32-bit: starts faster and uses less memory (the registry is read in its 64-bit view).
& "$framework\csc.exe" /nologo /target:winexe /optimize+ /platform:x86 "/out:$out\SwitchBrowser.exe" `
    "/win32icon:$root\setup\app.ico" "/resource:$out\card.xaml,card.xaml" `
    "/resource:$PSScriptRoot\settings.xaml,settings.xaml" "/resource:$PSScriptRoot\whatsnew.xaml,whatsnew.xaml" $references `
    "$PSScriptRoot\SwitchBrowser.cs" "$PSScriptRoot\Toggle.cs" "$PSScriptRoot\LightToggle.cs" "$PSScriptRoot\LightPainter.cs" `
    "$PSScriptRoot\Policies.cs" "$PSScriptRoot\SettingsWindow.cs" "$PSScriptRoot\PinEffect.cs"
if ($LASTEXITCODE -ne 0) { throw 'The build failed.' }
"built $out\SwitchBrowser.exe ($programVersion)"
