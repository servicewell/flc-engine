#Requires -Version 7.4
# Only for the optional Windows job. Keep the throwaway registry on loopback.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true
$previousServer = $env:TestContainerRegistryServer
$previousCache = $env:ORAS_CACHE
if (!$IsWindows -or $previousServer -or $env:TestContainerRegistryPassword) { throw 'Use an isolated Windows test host without registry credentials' }
$dir = [IO.Directory]::CreateTempSubdirectory('flc-oci-').FullName
$exe = Join-Path $dir 'zot.exe'
Invoke-WebRequest https://github.com/project-zot/zot/releases/download/v2.1.24/zot-windows-amd64-minimal.exe -OutFile $exe
if ((Get-FileHash $exe).Hash -ne '0bfdc7a4f36f6cdf44610bd154e8515bfa582be43ad893bff312487a98a3683b') { throw 'Unexpected registry digest' }
@{
    distSpecVersion = '1.1.0'
    storage = @{ rootDirectory = (Join-Path $dir 'storage') }
    http = @{ address = '127.0.0.1'; port = '5000' }
} | ConvertTo-Json | Set-Content "$dir/config.json"
$process = Start-Process -FilePath $exe -WorkingDirectory $dir -ArgumentList 'serve','config.json' -WindowStyle Hidden -PassThru -RedirectStandardError "$dir/error.log" -RedirectStandardOutput "$dir/out.log"
try {
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Seconds 1
        if ($process.HasExited) { throw "Registry failed to start. Inspect $dir" }
        try { $response = Invoke-WebRequest http://127.0.0.1:5000/v2/ -TimeoutSec 2 } catch { continue }
        if ($response.StatusCode -eq 200) { break }
    }
    if ($process.HasExited -or $response.StatusCode -ne 200) { throw 'Test registry unavailable' }
    $env:TestContainerRegistryServer = 'localhost:5000'
    # Isolate this run. Within each assembly the shared ORAS collection serializes cache writers.
    $env:ORAS_CACHE = Join-Path $dir 'cache'
    ./build/Test-Gate.ps1 Adapters
} finally {
    $env:TestContainerRegistryServer = $previousServer
    $env:ORAS_CACHE = $previousCache
    if (!$process.HasExited) { $process.Kill(); $process.WaitForExit() }
    Write-Output "Registry scratch directory: $dir"
}
