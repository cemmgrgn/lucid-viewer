# Fails if the program needs the Visual C++ runtime DLLs (vcruntime140.dll, msvcp140.dll, ...). They are not part of
# Windows and can not be shipped with a GPL program. Without them LucidViewer.exe does not start and the setup waits
# forever for "LucidViewer.exe /registerconvertmenu".
#
#   tests\check_runtime.ps1 <folder>        what is loaded when LucidViewer.exe starts
#   tests\check_runtime.ps1 <folder> -All   every EXE and DLL in the folder

param(
    [Parameter(Mandatory)][string]$Folder,
    [switch]$All
)

$ErrorActionPreference = "Stop"
$vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$dumpbin = Get-ChildItem "$vs\VC\Tools\MSVC\*\bin\Hostx64\x64\dumpbin.exe" | Select-Object -Last 1
if (-not $dumpbin) { throw "dumpbin.exe was not found" }

# DLLs loaded together with the file, without the delay loaded ones
function Get-Imports([string]$Path) {
    $text = (& $dumpbin.FullName /nologo /dependents $Path) -join "`n"
    if ($LASTEXITCODE -ne 0) { throw "dumpbin failed for $Path" }
    $text = ($text -split "Image has the following delay load dependencies")[0]
    [regex]::Matches($text, '(?im)^\s+(\S+\.dll)\s*$') | ForEach-Object { $_.Groups[1].Value }
}

$exe = Join-Path $Folder "LucidViewer.exe"
if (-not (Test-Path $exe)) { throw "$exe was not found" }
$todo = New-Object System.Collections.Queue
if ($All) {
    Get-ChildItem $Folder -File | Where-Object { $_.Extension -in ".exe", ".dll" } | ForEach-Object { $todo.Enqueue($_.FullName) }
} else {
    $todo.Enqueue((Resolve-Path $exe).Path)
}

$seen = @{}
$bad = 0
while ($todo.Count -gt 0) {
    $file = $todo.Dequeue()
    if ($seen[$file]) { continue }
    $seen[$file] = $true
    $imports = @(Get-Imports $file)
    if ($imports.Count -eq 0) { throw "No imports were read from $file" }
    foreach ($dll in $imports) {
        if ($dll -match '^(vcruntime|msvcp|concrt|vcomp|vccorlib)\d') {
            Write-Host "$(Split-Path $file -Leaf) needs $dll"
            $bad++
        }
        $local = Join-Path $Folder $dll
        if (Test-Path $local) { $todo.Enqueue((Resolve-Path $local).Path) }
    }
}
Write-Host "Checked $($seen.Count) files, $bad references to the Visual C++ runtime"
if ($bad -gt 0) { exit 1 }
exit 0
