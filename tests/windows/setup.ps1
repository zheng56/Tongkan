$ErrorActionPreference = 'Stop'
$setup = (Get-ChildItem out\*-Setup.exe).FullName
$folder = Join-Path $env:LOCALAPPDATA 'Programs\Tongkan'
function Invoke-Checked([string]$File, [string]$Arguments) {
    $process = Start-Process -FilePath $File -ArgumentList $Arguments -PassThru
    if (!$process.WaitForExit(60000)) { $process.Kill(); throw "Timeout: $File" }
    if ($process.ExitCode -ne 0) { throw "Failed $File exit code $($process.ExitCode)" }
}
if (Test-Path $folder) { throw 'Run only on a fresh test machine' }
Invoke-Checked $setup '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART'
try {
    Invoke-Checked "$folder\Tongkan.exe" '--smoke-test'
    Write-Host 'Startup, desktop mode, chat UI and capture API OK'
} finally {
    Invoke-Checked "$folder\unins000.exe" '/VERYSILENT /NORESTART'
}
if (Test-Path "$folder\Tongkan.exe") { throw 'Uninstall failed' }
$hash = (Get-FileHash $setup).Hash.ToLowerInvariant()
"$hash  $(Split-Path $setup -Leaf)" | Set-Content out\SHA256SUMS.txt -Encoding ascii
