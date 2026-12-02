$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $projectRoot 'GUION_DEMO.txt'
$deliveryDirectory = Join-Path $projectRoot 'entrega'
$segmentsDirectory = Join-Path $deliveryDirectory 'audio-segmentos'
$outputPath = Join-Path $deliveryDirectory 'narracion.wav'
$deckPath = Join-Path $deliveryDirectory 'demo-cowrie.html'
$deliveryScriptPath = Join-Path $deliveryDirectory 'Guion_Demo.txt'

if (-not (Test-Path -LiteralPath $scriptPath)) { throw "No encontré el guion en $scriptPath" }
New-Item -ItemType Directory -Path $deliveryDirectory -Force | Out-Null
New-Item -ItemType Directory -Path $segmentsDirectory -Force | Out-Null

$scenes = [System.Collections.Generic.List[object]]::new()
$current = $null
foreach ($line in Get-Content -LiteralPath $scriptPath -Encoding UTF8) {
    if ($line -match '^\[ESCENA\s+(\d+)\s*\|\s*([^\]]+)\]$') {
        if ($current) { $scenes.Add($current) }
        $current = [pscustomobject]@{ Number = [int]$Matches[1]; Label = $Matches[2].Trim(); Lines = [System.Collections.Generic.List[string]]::new() }
        continue
    }
    if ($current -and $line.Trim() -and $line.Trim() -ne 'FIN') { $current.Lines.Add($line.Trim()) }
}
if ($current) { $scenes.Add($current) }
if ($scenes.Count -lt 6) { throw "Se esperaban al menos seis escenas narradas; encontré $($scenes.Count)." }

Copy-Item -LiteralPath $scriptPath -Destination $deliveryScriptPath -Force
Add-Type -AssemblyName System.Speech
$synthesizer = New-Object System.Speech.Synthesis.SpeechSynthesizer
$ffprobe = (Get-Command ffprobe.exe -ErrorAction Stop).Source
$durations = [System.Collections.Generic.List[double]]::new()
$files = [System.Collections.Generic.List[string]]::new()

try {
    $voice = $synthesizer.GetInstalledVoices() | Where-Object { $_.VoiceInfo.Name -eq 'Microsoft Sabina Desktop' } | Select-Object -First 1
    if (-not $voice) { throw 'No está instalada Microsoft Sabina Desktop.' }
    $synthesizer.SelectVoice($voice.VoiceInfo.Name)
    $synthesizer.Rate = -1
    $synthesizer.Volume = 92

    foreach ($scene in $scenes) {
        $scenePath = Join-Path $segmentsDirectory ('escena-{0:D2}.wav' -f $scene.Number)
        $synthesizer.SetOutputToWaveFile($scenePath)
        $synthesizer.Speak(($scene.Lines -join ' '))
        $synthesizer.SetOutputToNull()
        $durationText = & $ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 $scenePath
        $duration = [double]::Parse(($durationText | Out-String).Trim(), [Globalization.CultureInfo]::InvariantCulture)
        $durations.Add($duration)
        $files.Add($scenePath)
    }

    $first = [IO.File]::ReadAllBytes($files[0])
    if ($first.Length -lt 46 -or [Text.Encoding]::ASCII.GetString($first, 0, 4) -ne 'RIFF' -or [Text.Encoding]::ASCII.GetString($first, 8, 4) -ne 'WAVE') {
        throw 'El WAV generado no tiene el encabezado RIFF/WAVE esperado.'
    }
    [long]$totalData = 0
    foreach ($scenePath in $files) {
        $bytes = [IO.File]::ReadAllBytes($scenePath)
        $dataSize = [BitConverter]::ToUInt32($bytes, 42)
        if ($bytes.Length -ne (46 + $dataSize)) { throw "El tamaño PCM no coincide con el encabezado en $scenePath" }
        if ([Text.Encoding]::ASCII.GetString($bytes, 22, 16) -ne [Text.Encoding]::ASCII.GetString($first, 22, 16)) { throw 'Las escenas WAV no comparten el mismo formato PCM.' }
        $totalData += $dataSize
    }
    if ($totalData -gt [uint32]::MaxValue - 38) { throw 'La narración excede el límite del contenedor WAV RIFF.' }
    $header = [byte[]]$first[0..45]
    [Buffer]::BlockCopy([BitConverter]::GetBytes([uint32]($totalData + 38)), 0, $header, 4, 4)
    [Buffer]::BlockCopy([BitConverter]::GetBytes([uint32]$totalData), 0, $header, 42, 4)
    $output = [IO.File]::Create($outputPath)
    try {
        $output.Write($header, 0, $header.Length)
        foreach ($scenePath in $files) {
            $input = [IO.File]::OpenRead($scenePath)
            try { $input.Position = 46; $input.CopyTo($output) }
            finally { $input.Dispose() }
        }
    }
    finally { $output.Dispose() }

    $cuePoints = [System.Collections.Generic.List[double]]::new()
    $elapsed = 0.0
    foreach ($duration in $durations) { $cuePoints.Add([Math]::Round($elapsed, 2)); $elapsed += $duration }
    $cueJson = ConvertTo-Json -InputObject @($cuePoints) -Compress
    $labelJson = ConvertTo-Json -InputObject @($scenes | ForEach-Object { $_.Label }) -Compress
    $durationLiteral = ([Math]::Round($elapsed, 2)).ToString([Globalization.CultureInfo]::InvariantCulture)
    $html = Get-Content -LiteralPath $deckPath -Raw -Encoding UTF8
    if ($html.Contains('__CUES_JSON__')) {
        $html = $html.Replace('__CUES_JSON__', $cueJson).Replace('__LABELS_JSON__', $labelJson).Replace('__DURATION__', $durationLiteral)
    }
    else {
        $cuePattern = 'const cues=\[[^\]]*\];const labels=\[[^\]]*\];const duration=[0-9.]+;'
        $replacement = "const cues=$cueJson;const labels=$labelJson;const duration=$durationLiteral;"
        $updated = [regex]::Replace($html, $cuePattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($match) $replacement }, 1)
        if ($updated -eq $html) { throw 'No encontré los marcadores de sincronización del deck.' }
        $html = $updated
    }
    [IO.File]::WriteAllText($deckPath, $html, [Text.UTF8Encoding]::new($false))
    Write-Output ("Narración Sabina creada: {0:N2} s ({1} escenas, WAV PCM unido sin recodificación)." -f $elapsed, $scenes.Count)
    Write-Output "WAV: $outputPath"
    Write-Output "Deck OBS sincronizado: $deckPath"
}
finally { $synthesizer.Dispose() }
