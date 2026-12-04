# The notification: a small dark capsule that drops in from the top of the screen.
# For a switch the whole capsule is the toggle: the browser's icon slides from one edge
# to the other. Brave is on the left, Chrome on the right.

function New-Card([string]$WindowTitle) {
    [xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent" Topmost="True"
        ShowInTaskbar="False" ShowActivated="False" ResizeMode="NoResize" SizeToContent="WidthAndHeight">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="FontFamily" Value="Segoe UI Semibold"/>
      <Setter Property="FontSize" Value="11.5"/>
      <Setter Property="Foreground" Value="#E6E6EA"/>
      <Setter Property="Background" Value="#2C2C32"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Face" CornerRadius="11" Background="{TemplateBinding Background}" Padding="11,3">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Face" Property="Opacity" Value="0.82"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <!-- No margin at the top edge of the window, so that the capsule falls in from above the screen. -->
  <Grid Width="310" Margin="16,0,16,18">
    <!-- Glass: what is behind shows through. The first two digits of each colour set how much. -->
    <Border x:Name="Card" Margin="0,8,0,0" Width="280" MinHeight="48" CornerRadius="24" BorderThickness="1.2">
      <Border.Background>
        <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
          <GradientStop Color="#A8485670" Offset="0"/>
          <GradientStop Color="#9C1A2132" Offset="0.5"/>
          <GradientStop Color="#A8233252" Offset="1"/>
        </LinearGradientBrush>
      </Border.Background>
      <Border.BorderBrush>
        <LinearGradientBrush StartPoint="0,0" EndPoint="0.25,1">
          <GradientStop Color="#C8FFFFFF" Offset="0"/>
          <GradientStop Color="#30FFFFFF" Offset="0.5"/>
          <GradientStop Color="#809CC2FF" Offset="1"/>
        </LinearGradientBrush>
      </Border.BorderBrush>
      <Border.Effect><DropShadowEffect BlurRadius="16" ShadowDepth="4" Opacity="0.32"/></Border.Effect>
      <Border.RenderTransform><TranslateTransform/></Border.RenderTransform>
      <Grid>
        <Border Height="19" Margin="13,1,13,0" VerticalAlignment="Top" CornerRadius="16,16,10,10" IsHitTestVisible="False">
          <Border.Background>
            <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
              <GradientStop Color="#48FFFFFF" Offset="0"/>
              <GradientStop Color="#00FFFFFF" Offset="1"/>
            </LinearGradientBrush>
          </Border.Background>
        </Border>
        <!-- Droplets shed on the way, in the colours of the icons. -->
        <Canvas>
          <Ellipse x:Name="Drop1" Width="9" Height="9" Canvas.Top="20" Fill="#EA4335" Opacity="0">
            <Ellipse.RenderTransform><TranslateTransform/></Ellipse.RenderTransform>
          </Ellipse>
          <Ellipse x:Name="Drop2" Width="8" Height="8" Canvas.Top="14" Fill="#FBBC05" Opacity="0">
            <Ellipse.RenderTransform><TranslateTransform/></Ellipse.RenderTransform>
          </Ellipse>
          <Ellipse x:Name="Drop3" Width="7" Height="7" Canvas.Top="25" Fill="#34A853" Opacity="0">
            <Ellipse.RenderTransform><TranslateTransform/></Ellipse.RenderTransform>
          </Ellipse>
        </Canvas>
        <DockPanel x:Name="Content" Margin="14,7">
          <Image x:Name="Logo" DockPanel.Dock="Left" Width="28" Height="28" Margin="0,0,10,0" Visibility="Collapsed"
                 RenderOptions.BitmapScalingMode="HighQuality"/>
          <StackPanel x:Name="Buttons" DockPanel.Dock="Right" Orientation="Horizontal" VerticalAlignment="Center"
                      Margin="8,0,0,0" Visibility="Collapsed">
            <Button x:Name="Later" Content="Not now"/>
            <Button x:Name="Install" Content="Update" Margin="6,0,0,0" Background="#4285F4" Foreground="#FFFFFF"/>
          </StackPanel>
          <StackPanel x:Name="Words" VerticalAlignment="Center">
            <TextBlock x:Name="Title" FontFamily="Segoe UI Semibold" FontSize="12.5" Foreground="#F4F4F6" TextWrapping="Wrap"/>
            <TextBlock x:Name="Detail" FontFamily="Segoe UI" FontSize="11" Foreground="#CDD3E0" TextWrapping="Wrap"/>
          </StackPanel>
        </DockPanel>
        <!-- The knob. It travels the full width of the capsule. -->
        <Grid x:Name="Knob" Width="38" Height="38" Margin="4,0,0,0" HorizontalAlignment="Left" VerticalAlignment="Center"
              Visibility="Collapsed">
          <Grid.RenderTransform><TranslateTransform/></Grid.RenderTransform>
          <!-- A blue drop around the icon; its tail points back the way it came. -->
          <Canvas x:Name="Tail" RenderTransformOrigin="0.5,0.5">
            <Canvas.RenderTransform><ScaleTransform/></Canvas.RenderTransform>
            <Path x:Name="Water" Opacity="0" Data="M 19,-1 C 5,-1 -6,8 -22,14 C -34,18 -46,17 -46,19 C -46,21 -34,20 -22,24 C -6,30 5,39 19,39 C 30,39 39,30 39,19 C 39,8 30,-1 19,-1 Z">
              <Path.Fill>
                <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                  <GradientStop Color="#204285F4" Offset="0"/>
                  <GradientStop Color="#FF4285F4" Offset="0.65"/>
                </LinearGradientBrush>
              </Path.Fill>
              <Path.RenderTransform><ScaleTransform CenterX="19" CenterY="19"/></Path.RenderTransform>
            </Path>
          </Canvas>
          <!-- The ripple on landing. -->
          <Ellipse x:Name="Ring" StrokeThickness="2.5" Opacity="0" RenderTransformOrigin="0.5,0.5">
            <Ellipse.Stroke>
              <LinearGradientBrush StartPoint="0,0" EndPoint="1,1">
                <GradientStop Color="#EA4335" Offset="0"/>
                <GradientStop Color="#FBBC05" Offset="0.35"/>
                <GradientStop Color="#34A853" Offset="0.65"/>
                <GradientStop Color="#4285F4" Offset="1"/>
              </LinearGradientBrush>
            </Ellipse.Stroke>
            <Ellipse.RenderTransform><ScaleTransform/></Ellipse.RenderTransform>
          </Ellipse>
          <!-- The same icon as on the taskbar. Stretches while moving. -->
          <Grid x:Name="Face" RenderTransformOrigin="0.5,0.5">
            <Grid.RenderTransform><ScaleTransform/></Grid.RenderTransform>
            <Image x:Name="From" Width="36" Height="36" RenderOptions.BitmapScalingMode="HighQuality"/>
            <Image x:Name="To" Width="36" Height="36" Opacity="0" RenderOptions.BitmapScalingMode="HighQuality"/>
          </Grid>
        </Grid>
      </Grid>
    </Border>
  </Grid>
</Window>
'@
    $window = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
    $window.Title = $WindowTitle
    $window.FindName('Card').Tag = $window.FindName('Card').BorderBrush
    # Stay centred when the capsule changes width.
    $window.Add_SizeChanged({
        param($sender)
        $area = [Windows.SystemParameters]::WorkArea
        $sender.Left = $area.Left + ($area.Width - $sender.ActualWidth) / 2
    })
    $window.Top = [Windows.SystemParameters]::WorkArea.Top
    $window
}

function New-Animation([double]$To, [int]$Milliseconds, $Ease, [int]$Delay = 0) {
    $animation = New-Object Windows.Media.Animation.DoubleAnimation
    $animation.To = $To
    $animation.Duration = New-Object Windows.Duration([TimeSpan]::FromMilliseconds($Milliseconds))
    $animation.BeginTime = [TimeSpan]::FromMilliseconds($Delay)
    if ($Ease) { $animation.EasingFunction = $Ease }
    $animation
}

# Animation through several values, given as pairs of milliseconds and value. The property
# goes back to its own value afterwards.
function New-Frames([double[]]$Pairs) {
    $animation = New-Object Windows.Media.Animation.DoubleAnimationUsingKeyFrames
    $animation.FillBehavior = 'Stop'
    $ease = New-Object Windows.Media.Animation.SineEase
    $ease.EasingMode = 'EaseInOut'
    for ($i = 0; $i -lt $Pairs.Count; $i += 2) {
        $time = [Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds($Pairs[$i]))
        $null = $animation.KeyFrames.Add((New-Object Windows.Media.Animation.EasingDoubleKeyFrame($Pairs[$i + 1], $time, $ease)))
    }
    $animation
}

# State is busy, done, fail or ask (shows the update buttons).
function Set-Card($Window, $Title, $Detail, [string]$State = 'busy') {
    $card = $Window.FindName('Card')
    $card.Width = if ($State -eq 'ask') { 310 } else { 280 }
    # The text keeps its width while the capsule changes size, so that it never re-wraps.
    $content = $Window.FindName('Content')
    $content.Width = $card.Width - 2 - $content.Margin.Left - $content.Margin.Right
    $Window.FindName('Title').Text = $Title
    $Window.FindName('Detail').Text = $Detail
    $Window.FindName('Buttons').Visibility = if ($State -eq 'ask') { 'Visible' } else { 'Collapsed' }
    if ($State -eq 'done') {
        $brush = New-Object Windows.Media.LinearGradientBrush
        $brush.EndPoint = New-Object Windows.Point(1, 0)
        $stops = @{ '#EA4335' = 0; '#FBBC05' = 0.33; '#34A853' = 0.66; '#4285F4' = 1 }
        foreach ($colour in $stops.Keys) {
            $brush.GradientStops.Add((New-Object Windows.Media.GradientStop([Windows.Media.ColorConverter]::ConvertFromString($colour), $stops[$colour])))
        }
        $card.BorderBrush = $brush
    }
    elseif ($State -eq 'fail') {
        $card.BorderBrush = (New-Object Windows.Media.BrushConverter).ConvertFromString('#E0EA4335')
    }
    else {
        if (-not $card.Tag) { $card.Tag = $card.BorderBrush }
        $card.BorderBrush = $card.Tag
    }
    # A failure shakes its head.
    if ($State -eq 'fail') {
        $card.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty,
            (New-Frames 0, 0, 70, -10, 150, 9, 230, -7, 310, 5, 390, -2, 460, 0))
    }
}

function Get-IconPicture($IconFile) {
    if (-not $IconFile -or -not (Test-Path $IconFile)) { return }
    $decoder = [Windows.Media.Imaging.BitmapDecoder]::Create([uri]$IconFile, 'None', 'OnLoad')
    $decoder.Frames | Where-Object PixelWidth -eq 64 | Select-Object -First 1
}

# A single picture on the capsule (used by the update question).
function Set-CardLogo($Window, $IconFile) {
    $logo = $Window.FindName('Logo')
    $logo.Source = Get-IconPicture $IconFile
    $logo.Visibility = 'Visible'
}

# Puts the knob at the edge of the current browser, ready to slide to the other edge.
function Set-CardToggle($Window, $FromIconFile, $ToIconFile, [bool]$ToRight) {
    $Window.FindName('From').Source = Get-IconPicture $FromIconFile
    $Window.FindName('To').Source = Get-IconPicture $ToIconFile
    # The text sits in the middle, clear of the knob at either edge.
    $Window.FindName('Content').Margin = New-Object Windows.Thickness(48, 7, 48, 7)
    foreach ($name in 'Title', 'Detail') { $Window.FindName($name).TextAlignment = 'Center' }
    # Capsule width less the knob, its margin on both sides and the border.
    $travel = 280 - 38 - 8 - 2
    $knob = $Window.FindName('Knob')
    $knob.Visibility = 'Visible'
    $knob.RenderTransform.X = if ($ToRight) { 0 } else { $travel }
    $knob.Tag = if ($ToRight) { $travel } else { 0 }
}

# Slides the knob from edge to edge. It stretches on the way, leaves a streak, changes its
# picture and ripples on landing; the text (set right after this call) follows it in.
function Move-CardToggle($Window) {
    $knob = $Window.FindName('Knob')
    $ease = New-Object Windows.Media.Animation.CubicEase
    $ease.EasingMode = 'EaseInOut'
    $knob.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Animation $knob.Tag 700 $ease))

    $face = $Window.FindName('Face').RenderTransform
    $face.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Frames 0, 1, 150, 0.9, 380, 1.45, 640, 1, 740, 0.84, 860, 1.07, 960, 1))
    $face.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Frames 0, 1, 150, 1.06, 380, 0.76, 640, 1, 740, 1.12, 860, 0.95, 960, 1))

    # The drop forms, draws out into a tail, and is pulled back in on landing.
    $toRight = $knob.Tag -gt 0
    $Window.FindName('Tail').RenderTransform.ScaleX = if ($toRight) { 1 } else { -1 }
    $water = $Window.FindName('Water')
    $water.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Frames 0, 0, 130, 1, 660, 1, 860, 0))
    $water.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleXProperty, (New-Frames 0, 0.4, 150, 0.7, 370, 1.5, 560, 1.15, 700, 0.4, 860, 0.3))
    $water.RenderTransform.BeginAnimation([Windows.Media.ScaleTransform]::ScaleYProperty, (New-Frames 0, 0.9, 150, 1.05, 370, 0.82, 700, 1.1, 860, 0.9))

    # Three droplets break off behind it and fall.
    $travel = $Window.FindName('Card').Width - 48
    foreach ($i in 1..3) {
        $droplet = $Window.FindName("Drop$i")
        $share = 0.18 + 0.2 * ($i - 1)
        if (-not $toRight) { $share = 1 - $share }
        [Windows.Controls.Canvas]::SetLeft($droplet, 4 + 19 + $travel * $share - $droplet.Width / 2)
        $start = 210 + 90 * ($i - 1)
        $droplet.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Frames 0, 0, $start, 0, ($start + 60), 1, ($start + 460), 0))
        $droplet.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Frames 0, 0, $start, 0, ($start + 460), 15))
    }

    $ring = $Window.FindName('Ring')
    $ring.BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Frames 0, 0, 640, 0, 700, 0.9, 1150, 0))
    foreach ($property in [Windows.Media.ScaleTransform]::ScaleXProperty, [Windows.Media.ScaleTransform]::ScaleYProperty) {
        $ring.RenderTransform.BeginAnimation($property, (New-Frames 0, 1, 640, 1, 1150, 1.7))
    }

    $Window.FindName('From').BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Animation 0 300 $null 200))
    $Window.FindName('To').BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Animation 1 300 $null 200))
    $Window.FindName('Words').BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Frames 0, 0, 520, 0, 860, 1))
}

# Lets the capsule animate, repaint and react to clicks while the script waits.
function Wait-Card($Window, [int]$Milliseconds = 50) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    do {
        # Never wait without a limit.
        $idle = $Window.Dispatcher.BeginInvoke([Windows.Threading.DispatcherPriority]::Background, [Action] {})
        if ($idle.Wait([TimeSpan]::FromMilliseconds(40)) -ne 'Completed') { $null = $idle.Abort() }
        Start-Sleep -Milliseconds 8
    } while ($clock.ElapsedMilliseconds -lt $Milliseconds)
}

# Falls in from above the screen as a round drop, bounces, and unfurls into the capsule.
function Show-Card($Window) {
    $card = $Window.FindName('Card')
    $slide = $card.RenderTransform
    $slide.Y = -100
    $Window.Show()
    $bounce = New-Object Windows.Media.Animation.BounceEase
    $bounce.Bounces = 2
    $bounce.Bounciness = 4
    $slide.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Animation 0 560 $bounce))

    $width = $card.Width
    $card.BeginAnimation([Windows.FrameworkElement]::WidthProperty, (New-Frames 0, 48, 440, 48, 700, ($width + 9), 820, $width))
    $Window.FindName('Content').BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Frames 0, 0, 600, 0, 860, 1))
    # A knob that starts on the right rides out with that edge.
    $knob = $Window.FindName('Knob')
    if ($knob.RenderTransform.X -gt 0) {
        $x = $knob.RenderTransform.X
        $knob.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Frames 0, 0, 440, 0, 700, ($x + 9), 820, $x))
    }
}

# Folds back into a drop and goes up the way it came.
function Close-Card($Window) {
    if ($Window.IsVisible) {
        $card = $Window.FindName('Card')
        $Window.FindName('Content').BeginAnimation([Windows.UIElement]::OpacityProperty, (New-Animation 0 120))
        $fold = New-Object Windows.Media.Animation.CubicEase
        $fold.EasingMode = 'EaseIn'
        $card.BeginAnimation([Windows.FrameworkElement]::WidthProperty, (New-Animation 48 260 $fold))
        $knob = $Window.FindName('Knob')
        $knob.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::XProperty, (New-Animation 0 260 $fold))
        $up = New-Object Windows.Media.Animation.BackEase
        $up.EasingMode = 'EaseIn'
        $up.Amplitude = 0.5
        $card.RenderTransform.BeginAnimation([Windows.Media.TranslateTransform]::YProperty, (New-Animation -100 300 $up 240))
        Wait-Card $Window 560
    }
    $Window.Close()
}
