# Installs a setup silently like winget does, runs the program and uninstalls it. For CI machines only: it renames the
# Visual C++ runtime DLLs of Windows, so the test sees a PC without the redistributable.

param([Parameter(Mandatory)][string]$Setup)

$ErrorActionPreference = "Stop"
if (-not $env:CI) { throw "This test changes System32, it only runs on a CI machine" }
$Setup = (Resolve-Path $Setup).Path

function Invoke-WithTimeout([string]$File, [string]$Arguments, [int]$Seconds) {
    $p = Start-Process $File -ArgumentList $Arguments -PassThru
    $null = $p.Handle # keeps the exit code readable
    if (-not $p.WaitForExit($Seconds * 1000)) {
        Get-Process | Where-Object MainWindowTitle | ForEach-Object { Write-Host "Open window: $($_.ProcessName): $($_.MainWindowTitle)" }
        & taskkill.exe /F /T /PID $p.Id | Out-Null
        throw "$File $Arguments did not end within $Seconds seconds"
    }
    if ($p.ExitCode -ne 0) { throw "$File $Arguments ended with exit code $($p.ExitCode)" }
}

Get-ChildItem "$env:SystemRoot\System32\*" -Include vcruntime140*.dll, msvcp140*.dll, concrt140*.dll | ForEach-Object {
    & takeown.exe /F $_.FullName | Out-Null
    & icacls.exe $_.FullName /grant "*S-1-5-32-544:F" | Out-Null
    Rename-Item $_.FullName "$($_.Name).off"
}
if (Test-Path "$env:SystemRoot\System32\vcruntime140.dll") { throw "The Visual C++ runtime is still there" }

foreach ($scope in "/CURRENTUSER", "/ALLUSERS") {
    Write-Host "== $scope"
    $dir = Join-Path $env:RUNNER_TEMP ("lucid" + $scope.Trim("/"))
    $log = "$dir.log"
    try {
        Invoke-WithTimeout $Setup "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- $scope /DIR=`"$dir`" /LOG=`"$log`"" 180
    } catch {
        if (Test-Path $log) { Get-Content $log -Tail 30 }
        throw
    }
    & "$PSScriptRoot\FuzzTests\run_corrupt_tests.ps1" -ExePath "$dir\LucidViewer.exe"
    if ($LASTEXITCODE -ne 0) { throw "The installed program failed the converter tests" }
    Invoke-WithTimeout "$dir\unins000.exe" "/VERYSILENT /SUPPRESSMSGBOXES /NORESTART" 120
}
Write-Host "Silent installation works for the user and for all users"
exit 0
