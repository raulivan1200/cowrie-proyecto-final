$ErrorActionPreference = 'Stop'

$projectRoot = Split-Path -Parent $PSScriptRoot
$scriptPath = Join-Path $projectRoot 'GUION_DEMO.txt'
$deliveryDirectory = Join-Path $projectRoot 'entrega'
$outputPath = Join-Path $deliveryDirectory 'narracion.wav'

if (-not (Test-Path -LiteralPath $scriptPath)) {
    throw "No encontré el guion en $scriptPath"
}

New-Item -ItemType Directory -Path $deliveryDirectory -Force | Out-Null

$spokenLines = Get-Content -LiteralPath $scriptPath -Encoding UTF8 | Where-Object {
    $_.Trim() -and
    $_ -notmatch '^\s*\[.*\]\s*$' -and
    $_ -notmatch '^\s*(PROYECTO FINAL:|Duración estimada:|Narración en español|El texto entre corchetes|FIN\s*$)'
}

$spokenText = $spokenLines -join "`r`n"
if (-not $spokenText.Trim()) {
    throw 'El guion no contiene texto para narrar.'
}

Add-Type -AssemblyName System.Speech
$synthesizer = New-Object System.Speech.Synthesis.SpeechSynthesizer

try {
    $sabina = $synthesizer.GetInstalledVoices() |
        Where-Object { $_.VoiceInfo.Name -eq 'Microsoft Sabina Desktop' } |
        Select-Object -First 1

    if (-not $sabina) {
        throw 'No está instalada Microsoft Sabina Desktop. Instala la voz de español de México y vuelve a intentarlo.'
    }

    $synthesizer.SelectVoice($sabina.VoiceInfo.Name)
    $synthesizer.Rate = 0
    $synthesizer.Volume = 90
    $synthesizer.SetOutputToWaveFile($outputPath)
    $synthesizer.Speak($spokenText)
    $synthesizer.SetOutputToNull()

    Write-Output "Narración creada: $outputPath"
}
finally {
    $synthesizer.Dispose()
}
