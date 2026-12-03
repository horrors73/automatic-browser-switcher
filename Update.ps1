# Offers a newer release after a switch. Nothing is downloaded or installed unless
# the user presses Update. At most one check a day.

$UpdateRepo = 'horrors73/automatic-browser-switcher'
$UpdateAsset = 'AutomaticBrowserSwitcher-Setup.exe'

# The version of the installed copy, or nothing when the script runs from somewhere else.
function Get-InstalledVersion {
    $key = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\{6F1C8B52-3D4A-4E7B-9C21-5A8E0D7F4B13}_is1'
    $entry = Get-ItemProperty -LiteralPath $key -ErrorAction SilentlyContinue
    if ($entry -and $entry.InstallLocation.TrimEnd('\') -eq $PSScriptRoot) { [version]$entry.DisplayVersion }
}

# The latest release on GitHub, with the SHA-256 that GitHub publishes for the setup file.
function Get-LatestRelease {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $release = Invoke-RestMethod "https://api.github.com/repos/$UpdateRepo/releases/latest" -TimeoutSec 5 -Headers @{ 'User-Agent' = 'AutomaticBrowserSwitcher' }
    $asset = $release.assets | Where-Object name -eq $UpdateAsset | Select-Object -First 1
    # Offer only a download from this repository that can be checked.
    if (-not $asset -or $asset.digest -notmatch '^sha256:[0-9a-f]{64}$') { return }
    if (-not $asset.browser_download_url.StartsWith("https://github.com/$UpdateRepo/releases/download/")) { return }
    [pscustomobject]@{
        Version = [version]$release.tag_name.TrimStart('v')
        Url     = $asset.browser_download_url
        Sha256  = $asset.digest.Substring(7)
    }
}

function New-UpdateWindow {
    [xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Switch Browser Update" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        Topmost="True" ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize"
        SizeToContent="Height" Width="420">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="FontFamily" Value="Segoe UI Semibold"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Foreground" Value="#FFFFFF"/>
      <Setter Property="Background" Value="#2E2E36"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Face" CornerRadius="8" Background="{TemplateBinding Background}" Padding="18,7">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Face" Property="Opacity" Value="0.85"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Border x:Name="Card" Margin="12" CornerRadius="12" Background="#1B1B1F" BorderBrush="#FF7A1A" BorderThickness="1.5">
    <Border.Effect><DropShadowEffect BlurRadius="14" ShadowDepth="3" Opacity="0.45"/></Border.Effect>
    <StackPanel Margin="16,14">
      <Grid>
        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Border x:Name="Badge" Width="36" Height="36" CornerRadius="18" Background="#FF7A1A" VerticalAlignment="Center">
          <TextBlock x:Name="Icon" FontFamily="Segoe Fluent Icons, Segoe MDL2 Assets" FontSize="18" Foreground="#1B1B1F"
                     HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <StackPanel Grid.Column="1" Margin="14,0,0,0" VerticalAlignment="Center">
          <TextBlock x:Name="Title" FontFamily="Segoe UI Semibold" FontSize="15" Foreground="#FFFFFF" TextWrapping="Wrap"/>
          <TextBlock x:Name="Detail" FontFamily="Segoe UI" FontSize="12" Foreground="#B8B8C0" TextWrapping="Wrap" Margin="0,2,0,0"/>
        </StackPanel>
      </Grid>
      <StackPanel x:Name="Buttons" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,12,0,0">
        <Button x:Name="Later" Content="Not now"/>
        <Button x:Name="Install" Content="Update" Margin="10,0,0,0" Background="#FF7A1A" Foreground="#1B1B1F"/>
      </StackPanel>
    </StackPanel>
  </Border>
</Window>
'@
    [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
}

function Set-UpdateText($Window, $Icon, $Title, $Detail, $Color = '#FF7A1A') {
    $brush = (New-Object Windows.Media.BrushConverter).ConvertFromString($Color)
    $Window.FindName('Icon').Text = [string][char]$Icon
    $Window.FindName('Title').Text = $Title
    $Window.FindName('Detail').Text = $Detail
    $Window.FindName('Badge').Background = $brush
    $Window.FindName('Card').BorderBrush = $brush
}

# Lets the window repaint and react to clicks while the script waits.
function Wait-UpdateUi($Window, [int]$Milliseconds = 50) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do {
        $Window.Dispatcher.Invoke([Action] {}, [Windows.Threading.DispatcherPriority]::Background)
        Start-Sleep -Milliseconds 15
    } while ($clock.ElapsedMilliseconds -lt $Milliseconds)
}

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
            Wait-UpdateUi $Window
        }
        if ($download.IsFaulted -or $download.IsCanceled) { throw 'The download failed.' }
        if ((Get-FileHash -LiteralPath $setup -Algorithm SHA256).Hash -ne $Release.Sha256) {
            throw 'The downloaded file did not match the published one, so it was not run.'
        }
        Set-UpdateText $Window 0xE895 'Installing' 'Your taskbar icon stays where it is'
        $process = Start-Process -FilePath $setup -ArgumentList '/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART' -PassThru
        $null = $process.Handle   # keeps the exit code readable
        while (-not $process.HasExited) { Wait-UpdateUi $Window 200 }
        if ($process.ExitCode -ne 0) { throw "Setup ended with code $($process.ExitCode)." }
    }
    finally { Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue }
}

# $SwitchLock is the switcher's mutex: if another switch starts, the question goes away.
function Invoke-UpdateCheck($SwitchLock, [int]$AskSeconds = 20) {
    $current = Get-InstalledVersion
    if (-not $current) { return }

    $folder = "$env:LOCALAPPDATA\AutomaticBrowserSwitcher"
    $stamp = "$folder\last-update-check.txt"
    $today = (Get-Date).ToString('yyyy-MM-dd')
    if ((Test-Path $stamp) -and (Get-Content $stamp -TotalCount 1) -eq $today) { return }
    $null = New-Item -ItemType Directory -Force $folder
    Set-Content $stamp $today

    $release = Get-LatestRelease
    if (-not $release -or $release.Version -le $current) { return }

    $window = New-UpdateWindow
    Set-UpdateText $window 0xE896 "Version $($release.Version) is available" "You have $current. Update now?"
    $choice = @{ Value = '' }
    $window.FindName('Install').Add_Click({ $choice.Value = 'install' }.GetNewClosure())
    $window.FindName('Later').Add_Click({ $choice.Value = 'later' }.GetNewClosure())
    $area = [Windows.SystemParameters]::WorkArea
    $window.Left = $area.Left + ($area.Width - $window.Width) / 2
    $window.Top = $area.Top + 4
    $window.Show()
    try {
        # Unanswered, the question goes away by itself, unless the pointer is on it.
        $clock = [Diagnostics.Stopwatch]::StartNew()
        while (-not $choice.Value -and $window.IsVisible) {
            Wait-UpdateUi $window 100
            if ($window.IsMouseOver) { $clock.Restart() }
            if ($clock.Elapsed.TotalSeconds -ge $AskSeconds) { return }
            if ($SwitchLock) {
                if (-not $SwitchLock.WaitOne(0)) { return }
                $SwitchLock.ReleaseMutex()
            }
        }
        if ($choice.Value -ne 'install') { return }

        $window.FindName('Buttons').Visibility = 'Collapsed'
        try {
            Set-UpdateText $window 0xE896 'Downloading' "Version $($release.Version)"
            Install-Release $window $release
            Set-UpdateText $window 0xE73E "Updated to version $($release.Version)" 'Ready for your next switch'
            Wait-UpdateUi $window 3000
        }
        catch {
            # The failure notice stays until it is clicked. The switch itself already worked.
            Set-UpdateText $window 0xE783 'Update failed' "$($_.Exception.Message) Click to dismiss." '#FF4D3D'
            $choice.Value = ''
            $window.Add_MouseLeftButtonUp({ $choice.Value = 'dismissed' }.GetNewClosure())
            while (-not $choice.Value -and $window.IsVisible) { Wait-UpdateUi $window 100 }
        }
    }
    finally { $window.Close() }
}
