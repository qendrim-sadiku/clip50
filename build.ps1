# Checks, tests and builds Clip50. Usage:  .\build.ps1          (build clip50.exe)
#                                          .\build.ps1 -Test    (run the tests only)
param([switch]$Test)
$tools = "$env:USERPROFILE\blood-tools"
$vc = Get-ChildItem "${env:ProgramFiles(x86)}\Microsoft Visual Studio\*\*\VC\Tools\MSVC\*" -Directory |
    Where-Object { Test-Path "$($_.FullName)\lib\x64\msvcrt.lib" } | Select-Object -Last 1 -ExpandProperty FullName
$kit = "${env:ProgramFiles(x86)}\Windows Kits\10"
$sdk = Get-ChildItem "$kit\Lib" -Directory | Where-Object { Test-Path "$($_.FullName)\ucrt\x64\ucrt.lib" } |
    Select-Object -Last 1 -ExpandProperty Name
if (-not $vc -or -not $sdk) { throw 'Visual Studio C++ Build Tools or the Windows SDK are missing.' }
$env:PATH = "$tools\blood\bin;$tools\llvm\LLVM\bin;$env:PATH"
$env:LIB = "$vc\lib\x64;$kit\Lib\$sdk\ucrt\x64;$kit\Lib\$sdk\um\x64"
$env:INCLUDE = "$vc\include;$kit\Include\$sdk\ucrt;$kit\Include\$sdk\um;$kit\Include\$sdk\shared"
Push-Location $PSScriptRoot
try {
    if ($Test) { blood test } else { blood build clip50.main -o clip50.exe }
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
} finally { Pop-Location }
