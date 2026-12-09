param(
    [Parameter(Mandatory=$true)]
    [string]$VmPath,
    [Parameter(Mandatory=$true)]
    [SecureString]$GuestPassword,
    [string]$GuestUser = 'kali',
    [int]$FrameRate = 1,
    [int]$HoldSeconds = 10,
    [int]$LeadInSeconds = 3,
    [int]$TailSeconds = 4
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$demoScript = Join-Path $PSScriptRoot 'demo-terminal-qa6.sh'
$buildDir = Join-Path $projectRoot '.presentation-build'
$captureDir = Join-Path $buildDir ('qa6-terminal-frames-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
$guestScript = '/home/kali/cowrie-lab-qa6-20261208/demo-terminal-qa6.sh'
$vmrun = Join-Path ${env:ProgramFiles(x86)} 'VMware\VMware Workstation\vmrun.exe'
$ffmpeg = (Get-Command ffmpeg.exe -ErrorAction Stop).Source
$credentialPointer = [IntPtr]::Zero
$restoreTextConsole = $false

if (-not (Test-Path -LiteralPath $VmPath -PathType Leaf)) { throw "No existe la VM: $VmPath" }
if (-not (Test-Path -LiteralPath $demoScript -PathType Leaf)) { throw "No existe el guion de comandos: $demoScript" }
if (-not (Test-Path -LiteralPath $vmrun -PathType Leaf)) { throw "No existe vmrun: $vmrun" }
if ($FrameRate -lt 1 -or $FrameRate -gt 4) { throw 'FrameRate debe estar entre 1 y 4.' }
if ($TailSeconds -lt 2) { throw 'TailSeconds debe ser al menos 2.' }
New-Item -ItemType Directory -Path $captureDir -Force | Out-Null

$credentialPointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($GuestPassword)
try {
    $plainPassword = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($credentialPointer)
    $passwordArgs = @('-T','ws','-gu',$GuestUser,'-gp',$plainPassword)
    & $vmrun @passwordArgs CopyFileFromHostToGuest $VmPath $demoScript $guestScript | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo copiar el guion de solo lectura a la VM.' }

    $quotedPassword = "'" + $plainPassword.Replace("'", "'\''") + "'"
    $quotedGuestScript = "'" + $guestScript.Replace("'", "'\''") + "'"
    $guestScriptText = "printf '%s\n' $quotedPassword | sudo -S -p '' openvt -s -w -- /usr/bin/env DEMO_HOLD_SECONDS=$HoldSeconds DEMO_LEAD_IN_SECONDS=$LeadInSeconds DEMO_TAIL_SECONDS=$TailSeconds /bin/bash $quotedGuestScript; exit 0"
    $guestArgs = @('-T','ws','-gu',$GuestUser,'-gp',$plainPassword,'runScriptInGuest',$VmPath,'-noWait','/bin/bash',$guestScriptText)
    & $vmrun @guestArgs | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo abrir una consola virtual de Kali dentro de VMware.' }
    $restoreTextConsole = $true

    # Dar tiempo a openvt para cambiar al VT y al guion para mostrar su primera consulta.
    Start-Sleep -Seconds ($LeadInSeconds + 1)
    $intervalMs = [int][Math]::Round(1000 / $FrameRate)
    $frameCount = 0
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $maxCaptureSeconds = ($HoldSeconds * 9) + $TailSeconds - 2
    while ($clock.Elapsed.TotalSeconds -lt $maxCaptureSeconds) {
        $frameClock = [Diagnostics.Stopwatch]::StartNew()
        $frameCount++
        $framePath = Join-Path $captureDir ('frame-{0:D5}.png' -f $frameCount)
        & $vmrun @passwordArgs captureScreen $VmPath $framePath | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'VMware no pudo guardar un fotograma de la pantalla real de Kali.' }
        if ((Get-Item -LiteralPath $framePath).Length -gt 150000) {
            Remove-Item -LiteralPath $framePath
            $frameCount--
            break
        }

        $remainingMs = $intervalMs - [int]$frameClock.ElapsedMilliseconds
        if ($remainingMs -gt 0) { Start-Sleep -Milliseconds $remainingMs }
    }
    if ($frameCount -lt 8) { throw 'Se capturaron muy pocos cuadros; no se generará un video incompleto.' }

    $capturePath = Join-Path $buildDir 'qa6-terminal-screen.mp4'
    $inputPattern = Join-Path $captureDir 'frame-%05d.png'
    $ffmpegArgs = @('-y','-v','error','-r',[string]$FrameRate,'-start_number','1','-i',$inputPattern,'-c:v','libx264','-preset','ultrafast','-crf','22','-pix_fmt','yuv420p','-movflags','+faststart',$capturePath)
    & $ffmpeg @ffmpegArgs
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo codificar la secuencia de capturas reales de VMware.' }

    Write-Output "Capturas directas de la pantalla de Kali: $captureDir"
    Write-Output "Fotogramas reales: $frameCount; video sin voz: $capturePath"
    Write-Output "Siguiente paso: .\scripts\generar-video-demo.ps1 -InputFrameDirectory '$captureDir'"
}
finally {
    if ($restoreTextConsole -and $plainPassword) {
        try {
            $restoreScript = "printf '%s\n' $quotedPassword | sudo -S -p '' chvt 7"
            & $vmrun @passwordArgs runScriptInGuest $VmPath /bin/bash $restoreScript | Out-Null
        } catch { }
    }
    if ($credentialPointer -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($credentialPointer) }
    $plainPassword = $null
}
