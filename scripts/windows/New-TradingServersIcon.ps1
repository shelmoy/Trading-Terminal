[CmdletBinding()]
param([Parameter(Mandatory)][string]$Path)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework
$xaml=@"
<Viewbox xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" Width="256" Height="256">
  <Grid Width="256" Height="256">
    <Border Margin="12,13,12,9" CornerRadius="60" Background="#55234092"/>
    <Border Margin="12,9,12,13" CornerRadius="58" BorderThickness="3">
      <Border.BorderBrush><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#EDFFFFFF"/><GradientStop Color="#405E80D8" Offset="0.63"/><GradientStop Color="#AE93CBFF" Offset="1"/></LinearGradientBrush></Border.BorderBrush>
      <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="0.85,1"><GradientStop Color="#C7F7FF"/><GradientStop Color="#66C0FF" Offset=".27"/><GradientStop Color="#5464E0" Offset=".65"/><GradientStop Color="#312B8E" Offset="1"/></LinearGradientBrush></Border.Background>
      <Grid>
        <Border CornerRadius="54" Margin="3"><Border.Background><RadialGradientBrush GradientOrigin="0,0" Center="0,0" RadiusX="1.05" RadiusY=".9"><GradientStop Color="#C9FFFFFF"/><GradientStop Color="#00FFFFFF" Offset="1"/></RadialGradientBrush></Border.Background></Border>
        <Border Width="137" Height="125" CornerRadius="28" Margin="26,28,0,0" BorderBrush="#437BCEFF" BorderThickness="2" Background="#314A6DFD"/>
        <Border Width="140" Height="125" CornerRadius="28" Margin="0,0,18,15" BorderThickness="3" BorderBrush="#B6F1FFFF">
          <Border.Background><LinearGradientBrush StartPoint="0,0" EndPoint="1,1"><GradientStop Color="#B6EFFFFF"/><GradientStop Color="#5D9FB3FD" Offset="1"/></LinearGradientBrush></Border.Background>
          <Canvas Width="92" Height="59" HorizontalAlignment="Center" VerticalAlignment="Center">
            <Path Data="M 3,49 L 31,27 L 53,34 L 88,7" Stroke="#263E81AE" StrokeThickness="12" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"/>
            <Path Data="M 3,45 L 31,23 L 53,30 L 88,3" Stroke="White" StrokeThickness="9" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"/>
          </Canvas>
        </Border>
      </Grid>
    </Border>
  </Grid>
</Viewbox>
"@
$icon=[Windows.Markup.XamlReader]::Parse($xaml)
$images=@()
foreach ($size in 16,20,24,32,40,48,64,128,256) {
    $icon.Width=$size; $icon.Height=$size
    $dimensions=New-Object Windows.Size $size,$size
    $icon.Measure($dimensions)
    $icon.Arrange((New-Object Windows.Rect $dimensions))
    $icon.UpdateLayout()
    $bitmap=New-Object Windows.Media.Imaging.RenderTargetBitmap $size,$size,96,96,([Windows.Media.PixelFormats]::Pbgra32)
    $bitmap.Render($icon)
    $encoder=New-Object Windows.Media.Imaging.PngBitmapEncoder
    $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
    $memory=New-Object IO.MemoryStream
    $encoder.Save($memory)
    $images+=,[pscustomobject]@{Size=$size;Bytes=$memory.ToArray()}
    $memory.Dispose()
}
$writer=New-Object IO.BinaryWriter ([IO.File]::Create($Path))
try {
    $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]$images.Count)
    $offset=6+16*$images.Count
    foreach ($image in $images) {
        $writer.Write([byte]($image.Size % 256)); $writer.Write([byte]($image.Size % 256))
        $writer.Write([uint16]0); $writer.Write([uint16]1); $writer.Write([uint16]32)
        $writer.Write([uint32]$image.Bytes.Length); $writer.Write([uint32]$offset)
        $offset+=$image.Bytes.Length
    }
    foreach ($image in $images) { $writer.Write([byte[]]$image.Bytes) }
} finally { $writer.Dispose() }
