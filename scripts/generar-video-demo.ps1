param(
    [Parameter(Mandatory=$true)]
    [string]$InputFrameDirectory,
    [int]$FrameRate = 1
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$configPath = Join-Path $projectRoot 'video\demo-qa6.json'
$outputPath = Join-Path $projectRoot 'video\QA6_terminal_real.mp4'
$vttPath = Join-Path $projectRoot 'video\QA6_terminal_real.vtt'
$posterPath = Join-Path $projectRoot 'video\QA6_terminal_poster.jpg'
$ffmpeg = (Get-Command ffmpeg.exe -ErrorAction Stop).Source
$ffprobe = (Get-Command ffprobe.exe -ErrorAction Stop).Source

if (-not (Test-Path -LiteralPath $InputFrameDirectory -PathType Container)) {
    throw "No existe la carpeta de capturas reales: $InputFrameDirectory"
}
if ($FrameRate -lt 1 -or $FrameRate -gt 4) { throw 'FrameRate debe estar entre 1 y 4.' }
$capturedFrames = @(Get-ChildItem -LiteralPath $InputFrameDirectory -Filter 'frame-*.png' -File | Sort-Object Name)
if ($capturedFrames.Count -lt 8) { throw 'Se requieren al menos ocho fotogramas guardados directamente desde VMware.' }
if ($capturedFrames | Where-Object { $_.Length -lt 1000 }) { throw 'Hay capturas vacías o incompletas; no se generará el video.' }

function Get-MediaInfo([string]$Path) {
    $json = (& $ffprobe -v error -show_entries format=duration -show_entries stream=codec_type,sample_rate,channels -of json $Path | Out-String)
    if ($LASTEXITCODE -ne 0) { throw "ffprobe no pudo leer $Path" }
    return ($json | ConvertFrom-Json)
}

function Get-Duration([string]$Path) {
    $info = Get-MediaInfo $Path
    return [double]::Parse([string]$info.format.duration,[Globalization.CultureInfo]::InvariantCulture)
}

function Format-VttTime([double]$Seconds) {
    return ([TimeSpan]::FromSeconds($Seconds)).ToString('hh\:mm\:ss\.fff')
}

$config = Get-Content -LiteralPath $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
$buildDir = Join-Path $projectRoot ('.presentation-build\narration-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$audioDir = Join-Path $buildDir 'audio'
$sequenceDir = Join-Path $buildDir 'frames'
New-Item -ItemType Directory -Path $audioDir,$sequenceDir -Force | Out-Null

Add-Type -AssemblyName System.Speech
$synth = [System.Speech.Synthesis.SpeechSynthesizer]::new()
$voice = $synth.GetInstalledVoices() | Where-Object { $_.VoiceInfo.Name -eq $config.voiceName } | Select-Object -First 1
if (-not $voice) {
    $synth.Dispose()
    throw "No está instalada la voz $($config.voiceName)."
}
$synth.SelectVoice($config.voiceName)
$synth.Rate = [int]$config.voiceRate
$synth.Volume = [int]$config.voiceVolume

$lines = [Collections.Generic.List[object]]::new()
$index = 0
foreach ($scene in $config.scenes) {
    foreach ($line in $scene.speech) {
        $index++
        $wavPath = Join-Path $audioDir ('voz-{0:D2}.wav' -f $index)
        $synth.SetOutputToWaveFile($wavPath)
        $synth.Speak([string]$line.text)
        $synth.SetOutputToNull()
        $info = Get-MediaInfo $wavPath
        $audioStream = $info.streams | Where-Object { $_.codec_type -eq 'audio' } | Select-Object -First 1
        $lines.Add([pscustomobject]@{
            Path = $wavPath
            Duration = [double]::Parse([string]$info.format.duration,[Globalization.CultureInfo]::InvariantCulture)
            SampleRate = [int]$audioStream.sample_rate
            Channels = [int]$audioStream.channels
            Caption = [string]$line.caption
        })
    }
}
$synth.Dispose()

$first = $lines[0]
foreach ($line in $lines) {
    if ($line.SampleRate -ne $first.SampleRate -or $line.Channels -ne $first.Channels) {
        throw 'La voz produjo WAV con formatos distintos.'
    }
}

$pausePath = Join-Path $audioDir 'silencio-entre-frases.wav'
$channelLayout = if ($first.Channels -eq 1) { 'mono' } else { 'stereo' }
$pauseText = ([double]$config.pauseBetweenLinesSeconds).ToString('0.000',[Globalization.CultureInfo]::InvariantCulture)
& $ffmpeg -y -v error -f lavfi -i "anullsrc=r=$($first.SampleRate):cl=$channelLayout" -t $pauseText -c:a pcm_s16le $pausePath
if ($LASTEXITCODE -ne 0) { throw 'No se pudo generar la pausa entre frases.' }

$concatPath = Join-Path $buildDir 'narration.ffconcat'
$concatLines = [Collections.Generic.List[string]]::new()
$concatLines.Add('ffconcat version 1.0')
foreach ($line in $lines) {
    $concatLines.Add("file '$($line.Path.Replace('\','/'))'")
    $concatLines.Add("file '$($pausePath.Replace('\','/'))'")
}
[IO.File]::WriteAllLines($concatPath,$concatLines,[Text.UTF8Encoding]::new($false))

$narrationPath = Join-Path $buildDir 'narration.wav'
& $ffmpeg -y -v error -f concat -safe 0 -i $concatPath -c:a pcm_s16le $narrationPath
if ($LASTEXITCODE -ne 0) { throw 'No se pudo unir la narración.' }

$vtt = [Text.StringBuilder]::new()
[void]$vtt.AppendLine('WEBVTT')
[void]$vtt.AppendLine()
$elapsed = 0.0
for ($i = 0; $i -lt $lines.Count; $i++) {
    $line = $lines[$i]
    [void]$vtt.AppendLine([string]($i + 1))
    [void]$vtt.AppendLine((Format-VttTime $elapsed) + ' --> ' + (Format-VttTime ($elapsed + $line.Duration)))
    [void]$vtt.AppendLine($line.Caption)
    if ($i -lt ($lines.Count - 1)) { [void]$vtt.AppendLine() }
    $elapsed += $line.Duration + [double]$config.pauseBetweenLinesSeconds
}
[IO.File]::WriteAllText($vttPath,$vtt.ToString(),[Text.UTF8Encoding]::new($false))

$voiceDuration = Get-Duration $narrationPath
$capturedDuration = $capturedFrames.Count / [double]$FrameRate
$targetDuration = [Math]::Max($voiceDuration,$capturedDuration)
$targetFrameCount = [int][Math]::Ceiling($targetDuration * $FrameRate)
for ($i = 0; $i -lt [Math]::Min($capturedFrames.Count,$targetFrameCount); $i++) {
    $destination = Join-Path $sequenceDir ('frame-{0:D5}.png' -f ($i + 1))
    Copy-Item -LiteralPath $capturedFrames[$i].FullName -Destination $destination
}
$lastSource = $capturedFrames[-1].FullName
for ($i = $capturedFrames.Count; $i -lt $targetFrameCount; $i++) {
    $destination = Join-Path $sequenceDir ('frame-{0:D5}.png' -f ($i + 1))
    Copy-Item -LiteralPath $lastSource -Destination $destination
}

$videoDuration = $targetFrameCount / [double]$FrameRate
$tailSeconds = [Math]::Max(0.0,$videoDuration - $voiceDuration)
$finalNarrationPath = $narrationPath
if ($tailSeconds -gt 0.02) {
    $tailPath = Join-Path $audioDir 'silencio-final.wav'
    $tailText = $tailSeconds.ToString('0.000',[Globalization.CultureInfo]::InvariantCulture)
    & $ffmpeg -y -v error -f lavfi -i "anullsrc=r=$($first.SampleRate):cl=$channelLayout" -t $tailText -c:a pcm_s16le $tailPath
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo preparar el cierre de audio.' }
    $tailConcatPath = Join-Path $buildDir 'narration-padded.ffconcat'
    $tailConcat = @('ffconcat version 1.0',"file '$($narrationPath.Replace('\','/'))'","file '$($tailPath.Replace('\','/'))'")
    [IO.File]::WriteAllLines($tailConcatPath,$tailConcat,[Text.UTF8Encoding]::new($false))
    $finalNarrationPath = Join-Path $buildDir 'narration-padded.wav'
    & $ffmpeg -y -v error -f concat -safe 0 -i $tailConcatPath -c:a pcm_s16le $finalNarrationPath
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo completar la pista de narración.' }
}

$inputPattern = Join-Path $sequenceDir 'frame-%05d.png'
$ffmpegArgs = @('-y','-v','error','-r',[string]$FrameRate,'-start_number','1','-i',$inputPattern,'-i',$finalNarrationPath,'-map','0:v:0','-map','1:a:0','-c:v','libx264','-preset','medium','-crf','20','-pix_fmt','yuv420p','-c:a','libvo_aacenc','-b:a','128k','-movflags','+faststart','-shortest',$outputPath)
& $ffmpeg @ffmpegArgs
if ($LASTEXITCODE -ne 0) { throw 'No se pudo unir las capturas directas de VMware con la narración.' }

$finalInfo = Get-MediaInfo $outputPath
if (-not ($finalInfo.streams | Where-Object { $_.codec_type -eq 'video' })) { throw 'El MP4 final no contiene video.' }
if (-not ($finalInfo.streams | Where-Object { $_.codec_type -eq 'audio' })) { throw 'El MP4 final no contiene audio.' }
$posterIndex = [Math]::Min($targetFrameCount,[Math]::Max(1,10 * $FrameRate))
$posterSource = Join-Path $sequenceDir ('frame-{0:D5}.png' -f $posterIndex)
& $ffmpeg -y -v error -i $posterSource -frames:v 1 -q:v 3 $posterPath
if ($LASTEXITCODE -ne 0) { throw 'No se pudo convertir una captura real en portada.' }
$sizeMb = [Math]::Round((Get-Item -LiteralPath $outputPath).Length / 1MB,1)
Write-Output ("Video armado desde {0} capturas directas de la pantalla real de Kali; voz Microsoft Raul; subtítulos VTT; {1:N1} MB." -f $capturedFrames.Count,$sizeMb)
