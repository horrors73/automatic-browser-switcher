# Chooses how the router test's switch notification looks, until the Settings window exists.
# EXPERIMENT - never release from this branch.
#   -Style     Light (default, about 11 MB) or Rich (the full animation, about 40 MB)
#   -Position  Center (default) or Right: top centre or top right, below the title bar
# Both stay on screen 5 seconds.
param([ValidateSet('Light', 'Rich')][string]$Style = 'Light', [ValidateSet('Center', 'Right')][string]$Position = 'Center')
$ErrorActionPreference = 'Stop'
$data = "$env:LOCALAPPDATA\AutomaticBrowserSwitcherRouterTest"
$null = New-Item -ItemType Directory -Force $data
Set-Content "$data\settings.txt" @("style=$($Style.ToLower())", "position=$($Position.ToLower())")
"Notification: $Style, top $($Position.ToLower()). It applies from the next switch."
