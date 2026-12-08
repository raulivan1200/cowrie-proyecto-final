$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$configPath = Join-Path $projectRoot 'video\demo-qa6.json'
$videoPath = Join-Path $projectRoot 'video\Demo_Proyecto_Final.mp4'
$vttPath = Join-Path $projectRoot 'video\Demo_Proyecto_Final.vtt'
$posterPath = Join-Path $projectRoot 'video\portada-demo-qa6.jpg'
$coverArtPath = Join-Path $projectRoot 'video\portada-watchdogs2-qa6.jpg'
$ffmpeg = (Get-Command ffmpeg.exe -ErrorAction Stop).Source
$config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
$script:config = $config
Add-Type -AssemblyName System.Speech
Add-Type -AssemblyName System.Drawing
if (-not (Test-Path -LiteralPath $coverArtPath -PathType Leaf)) { throw "Falta el arte de portada: $coverArtPath" }
$script:coverArt = [Drawing.Image]::FromFile($coverArtPath)

$buildPath = Join-Path $env:TEMP ('cowrie-qa6-video-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$framesPath = Join-Path $buildPath 'frames'
$audioPath = Join-Path $buildPath 'audio'
New-Item -ItemType Directory -Path $framesPath -Force | Out-Null
New-Item -ItemType Directory -Path $audioPath -Force | Out-Null

function Get-WaveInfo([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    if ([Text.Encoding]::ASCII.GetString($bytes,0,4) -ne 'RIFF' -or [Text.Encoding]::ASCII.GetString($bytes,8,4) -ne 'WAVE') { throw "WAV inválido: $Path" }
    $offset=12; $sampleRate=0; $byteRate=0; $channels=0; $bits=0; $blockAlign=0; $dataStart=-1; $dataSize=0
    while ($offset+8 -le $bytes.Length) {
        $chunk=[Text.Encoding]::ASCII.GetString($bytes,$offset,4); $size=[int][BitConverter]::ToUInt32($bytes,$offset+4); $start=$offset+8
        if ($chunk -eq 'fmt ' -and $size -ge 16) {
            $format=[BitConverter]::ToUInt16($bytes,$start); $channels=[BitConverter]::ToUInt16($bytes,$start+2)
            $sampleRate=[BitConverter]::ToUInt32($bytes,$start+4); $byteRate=[BitConverter]::ToUInt32($bytes,$start+8)
            $blockAlign=[BitConverter]::ToUInt16($bytes,$start+12); $bits=[BitConverter]::ToUInt16($bytes,$start+14)
            if ($format -ne 1) { throw "El WAV no es PCM: $Path" }
        }
        if ($chunk -eq 'data') { $dataStart=$start; $dataSize=$size }
        $offset=$start+$size+($size%2)
    }
    if ($dataStart -lt 0 -or $byteRate -le 0) { throw "Falta el bloque data en $Path" }
    return [pscustomobject]@{Bytes=$bytes;DataStart=$dataStart;DataSize=$dataSize;SampleRate=$sampleRate;ByteRate=$byteRate;Channels=$channels;Bits=$bits;BlockAlign=$blockAlign;Duration=($dataSize/[double]$byteRate)}
}

$synth=[System.Speech.Synthesis.SpeechSynthesizer]::new()
$voice=$synth.GetInstalledVoices() | Where-Object {$_.VoiceInfo.Name -eq $config.voiceName} | Select-Object -First 1
if (-not $voice) { throw "No está instalada $($config.voiceName); no se generará un video mudo." }
$synth.SelectVoice($config.voiceName); $synth.Rate=[int]$config.voiceRate; $synth.Volume=[int]$config.voiceVolume
$index=0
foreach ($scene in $config.scenes) {
    foreach ($line in $scene.speech) {
        $index++
        $wav=Join-Path $audioPath ('voz-{0:D2}.wav' -f $index)
        $synth.SetOutputToWaveFile($wav); $synth.Speak([string]$line.text); $synth.SetOutputToNull()
        $line | Add-Member -NotePropertyName wav -NotePropertyValue $wav -Force
        $line | Add-Member -NotePropertyName info -NotePropertyValue (Get-WaveInfo $wav) -Force
    }
}
$synth.Dispose()
$firstInfo=$null
foreach($scene in $config.scenes){foreach($line in $scene.speech){if($null -eq $firstInfo){$firstInfo=$line.info};if($line.info.SampleRate -ne $firstInfo.SampleRate -or $line.info.Channels -ne $firstInfo.Channels -or $line.info.Bits -ne $firstInfo.Bits){throw 'Los WAV de voz no comparten formato.'}}}

$fonts=@{
 title=[Drawing.Font]::new('Arial Black',42,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
 sub=[Drawing.Font]::new('Arial',20,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
 tiny=[Drawing.Font]::new('Arial',14,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
 cmd=[Drawing.Font]::new('Consolas',18,[Drawing.FontStyle]::Bold,[Drawing.GraphicsUnit]::Pixel)
 out=[Drawing.Font]::new('Consolas',21,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
 finaltitle=[Drawing.Font]::new('Arial Black',30,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
 small=[Drawing.Font]::new('Consolas',14,[Drawing.FontStyle]::Regular,[Drawing.GraphicsUnit]::Pixel)
}
$frames=[Collections.Generic.List[object]]::new(); $frameNo=0; $elapsed=0.0
$audio=[IO.MemoryStream]::new(); $cues=[Collections.Generic.List[object]]::new(); $cueNo=1

function Quantize-Seconds([double]$Seconds,[switch]$Ceiling){
    if($Ceiling){$count=[Math]::Ceiling($Seconds*$script:config.fps)}else{$count=[Math]::Round($Seconds*$script:config.fps)}
    if($count -lt 1){$count=1}
    return ($count/[double]$script:config.fps)
}
function Add-Frame([string]$Path,[double]$Seconds){
    if($Seconds -le 0){return}
    $duration=Quantize-Seconds $Seconds
    $count=[int][Math]::Round($duration*$script:config.fps)
    $script:frames.Add([pscustomobject]@{Path=$Path;Seconds=$duration;Count=$count})
    $script:elapsed += $duration
}
function Add-Silence([double]$Seconds){
    if($Seconds -le 0){return}
    $n=[int][Math]::Round($Seconds*$script:firstInfo.ByteRate)
    $n=$n-($n%$script:firstInfo.BlockAlign)
    if($n -gt 0){$z=[byte[]]::new($n);$script:audio.Write($z,0,$z.Length)}
}
function Add-Voice([object]$Line){$w=$Line.info;$script:audio.Write($w.Bytes,$w.DataStart,$w.DataSize)}
function Timecode([double]$s){
    $t=[TimeSpan]::FromMilliseconds([Math]::Round($s*1000))
    return ('{0:00}:{1:00}:{2:00}.{3:000}' -f [int]$t.TotalHours,$t.Minutes,$t.Seconds,$t.Milliseconds)
}

function New-Frame([object]$Scene,[string]$Command,[bool]$ShowOutput,[bool]$Cover,[bool]$Final){
    $path=Join-Path $framesPath ('{0:D5}.jpg' -f $script:frameNo);$script:frameNo++
    $bmp=[Drawing.Bitmap]::new([int]$config.width,[int]$config.height,[Drawing.Imaging.PixelFormat]::Format24bppRgb)
    $g=[Drawing.Graphics]::FromImage($bmp);$g.SmoothingMode=[Drawing.Drawing2D.SmoothingMode]::AntiAlias;$g.TextRenderingHint=[Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $paper=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#f5f5f2'));$black=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#171717'));$white=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#ffffff'));$lime=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#c8ef00'));$gray=[Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#bec3bd'))
    $g.Clear([Drawing.ColorTranslator]::FromHtml('#f5f5f2'))
    for($x=1010;$x -lt 1260;$x+=12){for($y=16;$y -lt 166;$y+=12){$g.FillEllipse($black,$x,$y,3,3)}}
    $g.FillRectangle($lime,0,0,1280,10)
    if($Cover){
        $g.FillPolygon($black,[Drawing.Point[]]@([Drawing.Point]::new(64,112),[Drawing.Point]::new(1208,98),[Drawing.Point]::new(1192,478),[Drawing.Point]::new(1128,490),[Drawing.Point]::new(1112,481),[Drawing.Point]::new(1057,502),[Drawing.Point]::new(1008,488),[Drawing.Point]::new(947,505),[Drawing.Point]::new(900,490),[Drawing.Point]::new(845,499),[Drawing.Point]::new(793,484),[Drawing.Point]::new(740,506),[Drawing.Point]::new(684,487),[Drawing.Point]::new(630,500),[Drawing.Point]::new(573,484),[Drawing.Point]::new(514,502),[Drawing.Point]::new(458,486),[Drawing.Point]::new(404,499),[Drawing.Point]::new(348,484),[Drawing.Point]::new(295,503),[Drawing.Point]::new(238,486),[Drawing.Point]::new(178,499),[Drawing.Point]::new(118,486),[Drawing.Point]::new(64,490)))
        $g.DrawImage($script:coverArt,[Drawing.Rectangle]::new(842,119,350,350))
        $coverPen=[Drawing.Pen]::new([Drawing.Color]::Black,5);$g.DrawRectangle($coverPen,842,119,350,350);$coverPen.Dispose()
        $g.FillRectangle($lime,98,145,280,38);$g.DrawString('QA6 · 8 DIC 2026',$fonts.tiny,$black,110,156)
        $g.DrawString('LABORATORIO',$fonts.title,$white,98,218);$g.DrawString('COWRIE',$fonts.title,$lime,98,278)
        $g.DrawString('UNA VM KALI · CUATRO ESPACIOS DE RED',$fonts.sub,$white,102,358)
        $g.FillRectangle($lime,100,416,740,6)
        $g.DrawString('RECREACIÓN VISUAL BASADA EN EVIDENCIA QA6',$fonts.sub,$white,102,430)
        $g.DrawString('No es una captura original de la terminal.',$fonts.sub,$white,102,454)
        $g.DrawString('Voz sintética local en español',$fonts.tiny,$black,934,570)
    }else{
        $g.FillRectangle($lime,76,38,274,29);$g.DrawString(([string]$Scene.eyebrow).ToUpperInvariant(),$fonts.tiny,$black,86,44)
        $titleFont=$fonts.title; if($Scene.sceneNo -eq 5){$titleFont=$fonts.finaltitle}; $g.DrawString(([string]$Scene.title).ToUpperInvariant(),$titleFont,$black,75,76)
        $g.FillRectangle($black,1035,40,165,40);$g.DrawString(('0'+[string]$Scene.sceneNo+' / 05'),$fonts.tiny,$white,1050,52)
        $g.FillRectangle($black,72,143,1136,473);$g.FillRectangle([Drawing.SolidBrush]::new([Drawing.ColorTranslator]::FromHtml('#303330')),72,143,1136,42)
        $g.FillEllipse($lime,94,157,12,12);$g.FillEllipse($white,116,157,12,12);$g.FillEllipse($gray,138,157,12,12)
        $g.DrawString('KALI · TERMINAL RECREADA',$fonts.tiny,$white,167,154)
        $g.FillRectangle($lime,860,149,330,28);$g.DrawString('RESUMEN · NO SALIDA ORIGINAL',$fonts.tiny,$black,870,155)
        if($Command){$g.DrawString('kali@qa6:~$ '+$Command,$fonts.cmd,$lime,98,210)}
        if($Final){
            $g.DrawString([string]$Scene.outputLabel,$fonts.tiny,$lime,98,264);$y=302
            foreach($line in $Scene.output){$g.DrawString([string]$line,$fonts.out,$white,98,$y);$y+=40}
            $g.DrawImage($script:coverArt,[Drawing.Rectangle]::new(868,226,310,310))
            $finalArtPen=[Drawing.Pen]::new([Drawing.Color]::White,4);$g.DrawRectangle($finalArtPen,868,226,310,310);$finalArtPen.Dispose()
            $g.FillRectangle($lime,868,542,310,28);$g.DrawString('CINCO VMs · PROPUESTA',$fonts.tiny,$black,882,548)
        }elseif($ShowOutput){
            $g.DrawString([string]$Scene.outputLabel,$fonts.tiny,$lime,98,264);$y=302
            foreach($line in $Scene.output){$g.DrawString([string]$line,$fonts.out,$white,98,$y);$y+=40}
        }else{
            $g.DrawString('Escribiendo la consulta...',$fonts.out,$white,98,284)
            $cursorX=[Math]::Min(1150,98+$Command.Length*10.6);$g.FillRectangle($lime,$cursorX,214,11,22)
        }
        $g.FillRectangle($lime,72,604,1136,12)
        $source=[string]$Scene.source;if($source.Length -gt 112){$source=$source.Substring(0,109)+'...'}
        $g.DrawString('FUENTE: '+$source,$fonts.small,$black,80,630)
        $g.DrawString('QA6 · 1 VM KALI · 4 ESPACIOS DE RED',$fonts.tiny,$black,80,671)
    }
    $bmp.Save($path,[Drawing.Imaging.ImageFormat]::Jpeg);$g.Dispose();$bmp.Dispose();$paper.Dispose();$black.Dispose();$white.Dispose();$lime.Dispose();$gray.Dispose()
    return $path
}

$coverFrame=New-Frame $null '' $false $true $false
Copy-Item -LiteralPath $coverFrame -Destination $posterPath -Force
$titleDuration=Quantize-Seconds ([double]$config.titleSeconds);Add-Frame $coverFrame $titleDuration;Add-Silence $titleDuration
foreach($scene in $config.scenes){
    $sceneIndex=[array]::IndexOf($config.scenes,$scene)+1
    $scene | Add-Member -NotePropertyName sceneNo -NotePropertyValue $sceneIndex -Force
    $command=[string]$scene.command
    if($command){
        $typingStep=Quantize-Seconds ([double]$config.typingSecondsPerCharacter)
        $beforeOutput=Quantize-Seconds ([double]$config.pauseBeforeOutputSeconds)
        $beforeNarration=Quantize-Seconds ([double]$config.pauseBeforeNarrationSeconds)
        for($i=1;$i -le $command.Length;$i++){
            $frame=New-Frame $scene $command.Substring(0,$i) $false $false $false
            Add-Frame $frame $typingStep
        }
        $full=New-Frame $scene $command $false $false $false
        Add-Frame $full $beforeOutput
        $result=New-Frame $scene $command $true $false $false
        Add-Frame $result $beforeNarration
        Add-Silence (($command.Length*$typingStep)+$beforeOutput+$beforeNarration)
    }else{
        $result=New-Frame $scene '' $true $false $true
        $beforeNarration=Quantize-Seconds ([double]$config.pauseBeforeNarrationSeconds)
        Add-Frame $result $beforeNarration
        Add-Silence $beforeNarration
    }
    $voiceOffset=0.0
    foreach($line in $scene.speech){
        $start=$elapsed+$voiceOffset;$info=$line.info
        $cues.Add([pscustomobject]@{No=$cueNo;Start=$start;End=($start+$info.Duration);Text=([string]$line.caption).Replace('\n',[Environment]::NewLine)})
        $cueNo++;Add-Voice $line;$voiceOffset+=$info.Duration
        if($line -ne $scene.speech[-1]){Add-Silence ([double]$config.pauseBetweenSentencesSeconds);$voiceOffset+=[double]$config.pauseBetweenSentencesSeconds}
    }
    $voiceAndHold=Quantize-Seconds ($voiceOffset+[double]$config.holdAfterNarrationSeconds) -Ceiling
    Add-Frame $result $voiceAndHold
    Add-Silence ($voiceAndHold-$voiceOffset)
}
$end=$config.scenes[-1]
$end.sceneNo=5
$endFrame=New-Frame $end '' $true $false $true
$endDuration=Quantize-Seconds ([double]$config.endCardSeconds);Add-Frame $endFrame $endDuration;Add-Silence $endDuration

$audioData=$audio.ToArray();$audio.Dispose();$audioFile=Join-Path $buildPath 'narracion.wav'
$wave=[IO.MemoryStream]::new();$writer=[IO.BinaryWriter]::new($wave)
$writer.Write([Text.Encoding]::ASCII.GetBytes('RIFF'));$writer.Write([uint32]($audioData.Length+36));$writer.Write([Text.Encoding]::ASCII.GetBytes('WAVE'))
$writer.Write([Text.Encoding]::ASCII.GetBytes('fmt '));$writer.Write([uint32]16);$writer.Write([uint16]1);$writer.Write([uint16]$firstInfo.Channels)
$writer.Write([uint32]$firstInfo.SampleRate);$writer.Write([uint32]$firstInfo.ByteRate);$writer.Write([uint16]$firstInfo.BlockAlign);$writer.Write([uint16]$firstInfo.Bits)
$writer.Write([Text.Encoding]::ASCII.GetBytes('data'));$writer.Write([uint32]$audioData.Length);$writer.Write($audioData);$writer.Flush()
[IO.File]::WriteAllBytes($audioFile,$wave.ToArray());$writer.Dispose();$wave.Dispose()

$vtt=[Text.StringBuilder]::new();[void]$vtt.AppendLine('WEBVTT');[void]$vtt.AppendLine()
foreach($cue in $cues){
    [void]$vtt.AppendLine([string]$cue.No)
    [void]$vtt.AppendLine((Timecode $cue.Start)+' --> '+(Timecode $cue.End))
    [void]$vtt.AppendLine([string]$cue.Text)
    if($cue.No -lt $cues.Count){[void]$vtt.AppendLine()}
}
[IO.File]::WriteAllText($vttPath,$vtt.ToString(),[Text.UTF8Encoding]::new($false))

$concat=Join-Path $buildPath 'timeline.ffconcat';$lines=[Collections.Generic.List[string]]::new();$lines.Add('ffconcat version 1.0')
foreach($frame in $frames){
    $safe=$frame.Path.Replace('\\','/')
    for($repeat=0;$repeat -lt $frame.Count;$repeat++){$lines.Add("file '$safe'")}
}
[IO.File]::WriteAllLines($concat,$lines,[Text.UTF8Encoding]::new($false))
$log=Join-Path $buildPath 'ffmpeg.log';$duration=([double]$elapsed).ToString('0.000',[Globalization.CultureInfo]::InvariantCulture)
$previousErrorActionPreference = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
& $ffmpeg -y -v error -r $config.fps -f concat -safe 0 -i $concat -i $audioFile -map 0:v:0 -map 1:a:0 -c:v libx264 -preset medium -crf 22 -pix_fmt yuv420p -c:a libvo_aacenc -b:a 128k -movflags +faststart -t $duration $videoPath *> $log
$ffmpegExit = $LASTEXITCODE
$ErrorActionPreference = $previousErrorActionPreference
if($ffmpegExit -ne 0){Get-Content $log;throw "FFmpeg falló. Registro: $log"}
$script:coverArt.Dispose()
foreach($font in $fonts.Values){$font.Dispose()}
$mb=[Math]::Round((Get-Item $videoPath).Length/1MB,1)
Write-Output ("MP4 creado: {0:N2} min · {1:N1} MB · {2} subtítulos VTT sincronizados." -f ($elapsed/60),$mb,$cues.Count)
Write-Output ("MP4: {0}" -f $videoPath)
Write-Output ("VTT: {0}" -f $vttPath)
Write-Output ("Temporales de render: {0}" -f $buildPath)
