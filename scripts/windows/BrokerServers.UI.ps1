# Desktop presentation only. Server actions remain in BrokerServers.ps1.
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
# Keep text and surfaces independent of desktop acrylic/GPU alpha composition.
[Windows.Media.RenderOptions]::ProcessRenderMode = [Windows.Interop.RenderMode]::SoftwareOnly
if (-not ('TradingGlassWindow' -as [type])) {
    Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class TradingGlassWindow {
    [DllImport("dwmapi.dll")] static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
    public static void Apply(IntPtr hwnd, bool dark, int caption) {
        int corner = 2, backdrop = 1, darkMode = dark ? 1 : 0;
        DwmSetWindowAttribute(hwnd, 33, ref corner, 4);
        DwmSetWindowAttribute(hwnd, 38, ref backdrop, 4);
        DwmSetWindowAttribute(hwnd, 20, ref darkMode, 4);
        DwmSetWindowAttribute(hwnd, 35, ref caption, 4);
    }
}
'@
}
[xml]$markup = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Trading Servers" Width="646" Height="510" MinWidth="510" MinHeight="465"
        WindowStartupLocation="CenterScreen" ResizeMode="CanResize"
        Background="{DynamicResource WindowBrush}" Foreground="{DynamicResource PrimaryBrush}"
        FontFamily="Segoe UI Variable Text, Segoe UI" FontSize="13" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <Style TargetType="Button">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource PrimaryBrush}"/>
      <Setter Property="Background" Value="{DynamicResource ButtonBrush}"/>
      <Setter Property="BorderBrush" Value="{DynamicResource EdgeBrush}"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="MinHeight" Value="43"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Surface" CornerRadius="15" Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}">
              <Border x:Name="Interaction" CornerRadius="14" BorderThickness="2" Background="Transparent">
                <Grid>
                  <Border CornerRadius="12" Background="{DynamicResource ButtonSheen}" IsHitTestVisible="False"/>
                  <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" RecognizesAccessKey="True"/>
                </Grid>
              </Border>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Interaction" Property="Background" Value="{DynamicResource HoverBrush}"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Interaction" Property="Background" Value="{DynamicResource PressedBrush}"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="Interaction" Property="BorderBrush" Value="{DynamicResource FocusBrush}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Surface" Property="Opacity" Value="0.48"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Foreground" Value="{DynamicResource PrimaryBrush}"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Border x:Name="HitArea" Padding="6" CornerRadius="7" Background="Transparent" BorderThickness="1">
              <Grid>
                <Grid.ColumnDefinitions><ColumnDefinition Width="28"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
                <Border x:Name="Toggle" Width="18" Height="18" CornerRadius="5"
                        BorderBrush="{DynamicResource MutedBrush}" BorderThickness="1" HorizontalAlignment="Left"/>
                <Path x:Name="Tick" Data="M 1,5 L 4,8 L 10,2" Stroke="{DynamicResource AccentTextBrush}"
                      StrokeThickness="1.8" Width="11" Height="10" Margin="4,0,0,0"
                      HorizontalAlignment="Left" VerticalAlignment="Center" Visibility="Collapsed"/>
                <ContentPresenter Grid.Column="1" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="Toggle" Property="Background" Value="{DynamicResource AccentBrush}"/>
                <Setter TargetName="Toggle" Property="BorderBrush" Value="{DynamicResource AccentBrush}"/>
                <Setter TargetName="Tick" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="HitArea" Property="Background" Value="{DynamicResource HoverBrush}"/></Trigger>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="HitArea" Property="BorderBrush" Value="{DynamicResource FocusBrush}"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.48"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Grid Background="{DynamicResource BackdropBrush}">
    <Grid Margin="30,24,30,20">
      <Grid.RowDefinitions>
        <RowDefinition Height="Auto"/><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/>
        <RowDefinition Height="*"/><RowDefinition Height="Auto"/>
      </Grid.RowDefinitions>
      <Grid Margin="1,0,0,24">
        <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Image x:Name="AppIcon" Width="57" Height="57" Margin="0,0,14,0" VerticalAlignment="Center"/>
        <StackPanel Grid.Column="1" VerticalAlignment="Center">
          <TextBlock Text="Trading Servers" FontSize="31" FontWeight="SemiBold" Foreground="{DynamicResource PrimaryBrush}"/>
          <TextBlock Text="Select a broker to start or manage its server." Margin="1,4,0,0" Foreground="{DynamicResource SecondaryBrush}"/>
        </StackPanel>
      </Grid>
      <Grid Grid.Row="1">
        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="13"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
        <Border CornerRadius="20" Background="{DynamicResource KotakGlass}" BorderBrush="{DynamicResource GlassRim}" BorderThickness="1" Padding="14,11,14,12">
          <Grid>
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
            <CheckBox x:Name="KotakCheck" AutomationProperties.Name="Kotak Neo" IsChecked="True">
              <StackPanel>
                <TextBlock Text="Kotak Neo" Foreground="{DynamicResource KotakNameBrush}" FontWeight="SemiBold" FontSize="17"/>
                <TextBlock Text="127.0.0.1:5000" Margin="0,3,0,0" Foreground="{DynamicResource MutedBrush}" FontSize="12"/>
              </StackPanel>
            </CheckBox>
            <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="12,9,0,1">
              <Ellipse Width="7" Height="7" Margin="0,0,8,0" Fill="{Binding Foreground, ElementName=KotakStatus}"/>
              <TextBlock x:Name="KotakStatus" Text="Checking&#x2026;" Foreground="{DynamicResource MutedBrush}" FontWeight="SemiBold"/>
            </StackPanel>
          </Grid>
        </Border>
        <Border Grid.Column="2" CornerRadius="20" Background="{DynamicResource FyersGlass}" BorderBrush="{DynamicResource GlassRim}" BorderThickness="1" Padding="14,11,14,12">
          <Grid>
            <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
            <CheckBox x:Name="FyersCheck" AutomationProperties.Name="FYERS" IsChecked="True">
              <StackPanel>
                <TextBlock Text="FYERS" Foreground="{DynamicResource FyersNameBrush}" FontWeight="SemiBold" FontSize="17"/>
                <TextBlock Text="127.0.0.1:5001" Margin="0,3,0,0" Foreground="{DynamicResource MutedBrush}" FontSize="12"/>
              </StackPanel>
            </CheckBox>
            <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="12,9,0,1">
              <Ellipse Width="7" Height="7" Margin="0,0,8,0" Fill="{Binding Foreground, ElementName=FyersStatus}"/>
              <TextBlock x:Name="FyersStatus" Text="Checking&#x2026;" Foreground="{DynamicResource MutedBrush}" FontWeight="SemiBold"/>
            </StackPanel>
          </Grid>
        </Border>
      </Grid>
      <UniformGrid Grid.Row="2" Columns="3" Margin="0,15,0,22">
        <Button x:Name="StartButton" Tag="Start" AutomationProperties.Name="Start" Margin="0,0,6,0"
                Background="{DynamicResource ActionGlass}" BorderBrush="{DynamicResource StartRimBrush}" Foreground="{DynamicResource ActionTextBrush}">
          <StackPanel Orientation="Horizontal">
            <Path Data="M 1,0 L 11,6 L 1,12 Z" Fill="{DynamicResource ActionTextBrush}" Width="11" Height="12" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <AccessText Text="_Start"/>
          </StackPanel>
        </Button>
        <Button x:Name="StopButton" Tag="Stop" AutomationProperties.Name="Stop" Margin="3,0"
                Background="{DynamicResource StopGlass}" BorderBrush="{DynamicResource StopRimBrush}" Foreground="{DynamicResource ActionTextBrush}">
          <StackPanel Orientation="Horizontal">
            <Rectangle Width="10" Height="10" RadiusX="2" RadiusY="2" Fill="{DynamicResource ActionTextBrush}" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <AccessText Text="Sto_p"/>
          </StackPanel>
        </Button>
        <Button x:Name="RestartButton" Tag="Restart" AutomationProperties.Name="Restart" Margin="6,0,0,0"
                Background="{DynamicResource RestartGlass}" BorderBrush="{DynamicResource RestartRimBrush}" Foreground="{DynamicResource ActionTextBrush}">
          <StackPanel Orientation="Horizontal">
            <Path Data="M 11,5 A 5,5 0 1 0 11,9 M 11,1 L 11,5.5 L 6.5,5.5" Stroke="{DynamicResource ActionTextBrush}"
                  StrokeThickness="1.6" StrokeLineJoin="Round" StrokeStartLineCap="Round" StrokeEndLineCap="Round"
                  Width="13" Height="13" Stretch="Uniform" VerticalAlignment="Center" Margin="0,0,8,0"/>
            <AccessText Text="_Restart"/>
          </StackPanel>
        </Button>
      </UniformGrid>
      <Grid Grid.Row="3">
        <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/></Grid.RowDefinitions>
        <TextBlock Text="Activity" Margin="3,0,0,8" FontWeight="SemiBold" Foreground="{DynamicResource PrimaryBrush}"/>
        <Border Grid.Row="1" CornerRadius="14" Background="{DynamicResource ActivityBrush}" BorderBrush="{DynamicResource GlassRim}" BorderThickness="1">
          <TextBox x:Name="Activity" AutomationProperties.Name="Activity log"
                   Text="Start opens the selected brokers in Chrome." IsReadOnly="True" TextWrapping="Wrap"
                   VerticalScrollBarVisibility="Auto" Background="Transparent" BorderThickness="0" Padding="13,9"
                   Foreground="{DynamicResource SecondaryBrush}" FontSize="12"/>
        </Border>
      </Grid>
      <TextBlock Grid.Row="4" Margin="3,11,0,0" Text="Closing this window keeps the servers running."
                 Foreground="{DynamicResource MutedBrush}" FontSize="11.5"/>
    </Grid>
  </Grid>
</Window>
'@
$reader = New-Object Xml.XmlNodeReader $markup
$window = [Windows.Markup.XamlReader]::Load($reader)
$reader.Close()
$checks = @{ Kotak = $window.FindName('KotakCheck'); Fyers = $window.FindName('FyersCheck') }
$labels = @{ Kotak = $window.FindName('KotakStatus'); Fyers = $window.FindName('FyersStatus') }
$buttons = @('StartButton', 'StopButton', 'RestartButton') | ForEach-Object { $window.FindName($_) }
$log = $window.FindName('Activity')
$iconPath = Join-Path $PSScriptRoot 'TradingServers-Prism.ico'
if (Test-Path -LiteralPath $iconPath) {
    # Load the pixels eagerly, so an open controller never locks its installed icon.
    $iconStream = [IO.File]::OpenRead($iconPath)
    try {
        $decoder = [Windows.Media.Imaging.BitmapDecoder]::Create($iconStream, [Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat, [Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $window.Icon = $decoder.Frames | Sort-Object PixelWidth -Descending | Select-Object -First 1
        $window.Icon.Freeze()
    } finally { $iconStream.Dispose() }
    $window.FindName('AppIcon').Source = $window.Icon
}
$themeState = @{ Mode = $null }
function Get-ControllerSystemTheme {
    if ([Windows.SystemParameters]::HighContrast) { return 'HighContrast' }
    try {
        $light = Get-ItemPropertyValue -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize' -Name AppsUseLightTheme -ErrorAction Stop
        if ([int]$light -eq 0) { return 'Dark' }
    } catch { }
    return 'Light'
}
function Set-ControllerTheme([string]$Mode, [switch]$Force) {
    if ($themeState.Mode -eq $Mode -and -not $Force) { return }
    $themeState.Mode = $Mode
    if ($Mode -eq 'Dark') {
        $palette = @{
            WindowBrush = '#191B1F'; PrimaryBrush = '#F5F6F8'; SecondaryBrush = '#D3D6DB'; MutedBrush = '#AAAFB8'
            EdgeBrush = '#656971'; ButtonBrush = '#303339'; ActivityBrush = '#1B1D21'
            AccentBrush = '#7CCBFF'; AccentTextBrush = '#081728'; FocusBrush = '#F8FBFF'
            HoverBrush = '#200D1728'; PressedBrush = '#400D1728'; ReadyBrush = '#8BDEC4'; WarningBrush = '#F8CE90'
            GradientStart = '#303238'; GradientEnd = '#17191D'
            KotakTop = '#4B3A32'; KotakBottom = '#292729'; KotakNameBrush = '#FFB37F'
            FyersTop = '#33455D'; FyersBottom = '#262B34'; FyersNameBrush = '#A3C9FF'
            RimTop = '#8A8E97'; RimBottom = '#494C53'
            ActionTop = '#58F5AE'; ActionBottom = '#14CF87'; StopTop = '#FF8391'; StopBottom = '#FF4865'
            RestartTop = '#FFE97B'; RestartBottom = '#FFC136'; ActionTextBrush = '#102032'
            StartRimBrush = '#A8FFDA'; StopRimBrush = '#FFC0CA'; RestartRimBrush = '#FFF3AF'; Sheen = '#41FFFFFF'
        }
    } elseif ($Mode -eq 'HighContrast') {
        $palette = @{
            WindowBrush = [Windows.SystemColors]::WindowColor; PrimaryBrush = [Windows.SystemColors]::WindowTextColor
            SecondaryBrush = [Windows.SystemColors]::WindowTextColor; MutedBrush = [Windows.SystemColors]::WindowTextColor
            EdgeBrush = [Windows.SystemColors]::WindowTextColor
            ButtonBrush = [Windows.SystemColors]::ControlColor; ActivityBrush = [Windows.SystemColors]::WindowColor
            AccentBrush = [Windows.SystemColors]::HighlightColor; AccentTextBrush = [Windows.SystemColors]::HighlightTextColor
            FocusBrush = [Windows.SystemColors]::WindowTextColor; HoverBrush = '#00000000'; PressedBrush = '#00000000'
            ReadyBrush = [Windows.SystemColors]::WindowTextColor; WarningBrush = [Windows.SystemColors]::WindowTextColor
            GradientStart = [Windows.SystemColors]::WindowColor; GradientEnd = [Windows.SystemColors]::WindowColor
            Sheen = '#00000000'
            KotakTop = [Windows.SystemColors]::WindowColor; KotakBottom = [Windows.SystemColors]::WindowColor
            FyersTop = [Windows.SystemColors]::WindowColor; FyersBottom = [Windows.SystemColors]::WindowColor
            KotakNameBrush = [Windows.SystemColors]::WindowTextColor; FyersNameBrush = [Windows.SystemColors]::WindowTextColor
            RimTop = [Windows.SystemColors]::WindowTextColor; RimBottom = [Windows.SystemColors]::WindowTextColor
            ActionTop = [Windows.SystemColors]::HighlightColor; ActionBottom = [Windows.SystemColors]::HighlightColor
            StopTop = [Windows.SystemColors]::HighlightColor; StopBottom = [Windows.SystemColors]::HighlightColor
            RestartTop = [Windows.SystemColors]::HighlightColor; RestartBottom = [Windows.SystemColors]::HighlightColor
            ActionTextBrush = [Windows.SystemColors]::HighlightTextColor
            StartRimBrush = [Windows.SystemColors]::WindowTextColor; StopRimBrush = [Windows.SystemColors]::WindowTextColor
            RestartRimBrush = [Windows.SystemColors]::WindowTextColor
        }
    } else {
        $palette = @{
            WindowBrush = '#F0F1F3'; PrimaryBrush = '#1F2329'; SecondaryBrush = '#444952'; MutedBrush = '#555C67'
            EdgeBrush = '#A5A9B2'; ButtonBrush = '#F5F6F8'; ActivityBrush = '#F7F8FA'
            AccentBrush = '#254F9B'; AccentTextBrush = '#FFFFFF'; FocusBrush = '#688FE1'
            HoverBrush = '#20172540'; PressedBrush = '#35172540'; ReadyBrush = '#176854'; WarningBrush = '#885115'
            GradientStart = '#F6F7F8'; GradientEnd = '#E5E7EB'
            KotakTop = '#FFF3EB'; KotakBottom = '#FCF7F3'; KotakNameBrush = '#973C14'
            FyersTop = '#ECF4FF'; FyersBottom = '#F4F7FC'; FyersNameBrush = '#194D9A'
            RimTop = '#FFFFFF'; RimBottom = '#A7ABB4'
            ActionTop = '#58F5AE'; ActionBottom = '#14CF87'; StopTop = '#FF8391'; StopBottom = '#FF4865'
            RestartTop = '#FFE97B'; RestartBottom = '#FFC136'; ActionTextBrush = '#102032'
            StartRimBrush = '#A8FFDA'; StopRimBrush = '#FFC0CA'; RestartRimBrush = '#FFF3AF'; Sheen = '#41FFFFFF'
        }
    }
    foreach ($key in @($palette.Keys | Where-Object { $_ -like '*Brush' })) {
        $color = [Windows.Media.ColorConverter]::ConvertFromString([string]$palette[$key])
        $brush = New-Object Windows.Media.SolidColorBrush($color)
        $brush.Freeze()
        $window.Resources[$key] = $brush.PSObject.BaseObject
    }
    $vertical = New-Object Windows.Point(0.15, 1)
    $sheenEnd = New-Object Windows.Point(0.45, 0.8)
    foreach ($surface in @(
        @('BackdropBrush','GradientStart','GradientEnd'),
        @('KotakGlass','KotakTop','KotakBottom'),
        @('FyersGlass','FyersTop','FyersBottom'),
        @('GlassRim','RimTop','RimBottom'),
        @('ActionGlass','ActionTop','ActionBottom'),
        @('StopGlass','StopTop','StopBottom'),
        @('RestartGlass','RestartTop','RestartBottom'),
        @('ButtonSheen','Sheen',$null)
    )) {
        $brush = New-Object Windows.Media.LinearGradientBrush
        $brush.StartPoint = New-Object Windows.Point(0, 0)
        $brush.EndPoint = if ($surface[0] -eq 'ButtonSheen') { $sheenEnd } else { $vertical }
        $top = [Windows.Media.ColorConverter]::ConvertFromString([string]$palette[$surface[1]])
        $bottom = if ($surface[2]) { [Windows.Media.ColorConverter]::ConvertFromString([string]$palette[$surface[2]]) } else { [Windows.Media.Colors]::Transparent }
        $brush.GradientStops.Add((New-Object Windows.Media.GradientStop($top, 0)))
        $brush.GradientStops.Add((New-Object Windows.Media.GradientStop($bottom, 1)))
        $brush.Freeze()
        $window.Resources[$surface[0]] = $brush.PSObject.BaseObject
    }
    $handle = (New-Object Windows.Interop.WindowInteropHelper $window).Handle
    if ($handle -ne [IntPtr]::Zero) {
        $baseColor = $window.Resources['WindowBrush'].Color
        $captionColor = [int]$baseColor.R -bor ([int]$baseColor.G -shl 8) -bor ([int]$baseColor.B -shl 16)
        $darkCaption = $Mode -eq 'Dark' -or ($Mode -eq 'HighContrast' -and $baseColor.R -lt 128)
        [TradingGlassWindow]::Apply($handle, $darkCaption, $captionColor)
    }
}
Set-ControllerTheme -Mode (Get-ControllerSystemTheme)
$window.Add_SourceInitialized({
    $handle = (New-Object Windows.Interop.WindowInteropHelper $window).Handle
    Set-ControllerTheme -Mode (Get-ControllerSystemTheme) -Force
})
$runtime = @{ NextTheme = [datetime]::MinValue; Operation = $null; Status = $null; NextStatus = [datetime]::MinValue; Output = $null; ErrorLog = $null }
$statusPath = Join-Path $StateRoot 'ui-status.json'
$engine = Join-Path ([Environment]::GetFolderPath('System')) 'WindowsPowerShell\v1.0\powershell.exe'
# This file is dot-sourced from the controller; use the controller for child actions.
$commonArgs = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -PrimaryRoot "{1}" -FyersRoot "{2}" -StateRoot "{3}" -StatusFile "{4}"' -f (Join-Path $PSScriptRoot 'BrokerServers.ps1'), $PrimaryRoot, $FyersRoot, $StateRoot, $statusPath
foreach ($button in $buttons) {
    $button.Add_Click({
        $names = @($instances | Where-Object { $checks[$_.Name].IsChecked } | ForEach-Object { $_.Name })
        if (-not $names.Count) { $log.Text = 'Select Kotak, FYERS, or both first.'; return }
        $target = if ($names.Count -eq 2) { 'All' } else { $names[0] }
        $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
        $runtime.Output = Join-Path $StateRoot "operation-$stamp.log"
        $runtime.ErrorLog = Join-Path $StateRoot "operation-$stamp.error.log"
        try {
            foreach ($control in $buttons) { $control.IsEnabled = $false }
            foreach ($control in $checks.Values) { $control.IsEnabled = $false }
            $log.Text = "$($this.Tag) requested for $($names -join ' + ')..."
            $runtime.Operation = Start-Process -FilePath $engine -ArgumentList ($commonArgs + ' -Action ' + $this.Tag + ' -Broker ' + $target) -WindowStyle Hidden -PassThru -RedirectStandardOutput $runtime.Output -RedirectStandardError $runtime.ErrorLog
        } catch {
            $log.Text = $_.Exception.Message
            foreach ($control in $buttons) { $control.IsEnabled = $true }
            foreach ($control in $checks.Values) { $control.IsEnabled = $true }
        }
    })
}
$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(900)
$timer.Add_Tick({
    if ((Get-Date) -ge $runtime.NextTheme) {
        Set-ControllerTheme -Mode (Get-ControllerSystemTheme)
        $runtime.NextTheme = (Get-Date).AddSeconds(2)
    }
    if ($runtime.Operation) {
        if (Test-Path -LiteralPath $runtime.Output) { $log.Text = (@(Get-Content -LiteralPath $runtime.Output -Encoding UTF8 -Tail 30) -join "`r`n") }
        if ($runtime.Operation.HasExited) {
            if (Test-Path -LiteralPath $runtime.ErrorLog) {
                $errorText = Get-Content -LiteralPath $runtime.ErrorLog -Encoding UTF8 -Raw
                if ($errorText) { $log.AppendText("`r`n$errorText"); $log.ScrollToEnd() }
            }
            $runtime.Operation.Dispose(); $runtime.Operation = $null; $runtime.NextStatus = [datetime]::MinValue
            foreach ($control in $buttons) { $control.IsEnabled = $true }
            foreach ($control in $checks.Values) { $control.IsEnabled = $true }
        }
    }
    if ($runtime.Status -and $runtime.Status.HasExited) { $runtime.Status.Dispose(); $runtime.Status = $null }
    if (-not $runtime.Operation -and -not $runtime.Status -and (Get-Date) -ge $runtime.NextStatus) {
        $runtime.Status = Start-Process -FilePath $engine -ArgumentList ($commonArgs + ' -Action Status') -WindowStyle Hidden -PassThru
        $runtime.NextStatus = (Get-Date).AddSeconds(8)
    }
    if (Test-Path -LiteralPath $statusPath) {
        try {
            foreach ($item in (Get-Content -LiteralPath $statusPath -Raw | ConvertFrom-Json)) {
                $labels[$item.Name].Text = $item.State
                $labels[$item.Name].SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty, $(if ($item.State -eq 'Ready') { 'ReadyBrush' } elseif ($item.State -eq 'Stopped') { 'MutedBrush' } else { 'WarningBrush' }))
            }
        } catch { }
    }
})
$window.Add_ContentRendered({ $timer.Start() })
$window.Add_Closed({ $timer.Stop() })
$window.ShowDialog() | Out-Null
