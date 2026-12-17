#Requires -Version 5.1
<#
.SYNOPSIS
  Build release Windows e gera um ZIP com a pasta do runner.

.EXAMPLE
  .\scripts\build-windows-zip.ps1

.EXAMPLE
  .\scripts\build-windows-zip.ps1 -SkipBuild
#>
param(
    [switch] $SkipBuild,
    [string] $OutputDir = 'dist'
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $root

function Write-Step([string]$msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Write-Ok([string]$msg)   { Write-Host "    $msg" -ForegroundColor Green }

$flutter = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutter) {
    $candidate = Join-Path $env:USERPROFILE 'develop\flutter\bin\flutter.bat'
    if (Test-Path $candidate) {
        $env:Path = "$(Split-Path $candidate -Parent);$env:Path"
    } else {
        throw 'Flutter não encontrado no PATH. Instale o SDK ou ajuste o PATH.'
    }
}

$pubspec = Get-Content 'pubspec.yaml' -Raw
if ($pubspec -notmatch 'version:\s*(\d+\.\d+\.\d+)\+(\d+)') {
    throw 'Não foi possível ler version: de pubspec.yaml'
}
$versionName = $Matches[1]
$versionCode = $Matches[2]

$releaseDir = Join-Path $root 'build\windows\x64\runner\Release'
$zipName = "facilite-plus-windows-$versionName+$versionCode.zip"
$outPath = Join-Path $root (Join-Path $OutputDir $zipName)

if (-not $SkipBuild) {
    Write-Step 'flutter build windows --release'
    flutter build windows --release
    if ($LASTEXITCODE -ne 0) {
        throw "flutter build windows falhou (exit $LASTEXITCODE)"
    }
}

if (-not (Test-Path $releaseDir)) {
    throw "Pasta de release não encontrada: $releaseDir"
}

$exe = Join-Path $releaseDir 'facilite_plus.exe'
if (-not (Test-Path $exe)) {
    throw "Executável não encontrado: $exe"
}

Write-Step "Empacotando $zipName"
New-Item -ItemType Directory -Force -Path (Split-Path $outPath -Parent) | Out-Null
if (Test-Path $outPath) {
    Remove-Item $outPath -Force
}

Compress-Archive -Path (Join-Path $releaseDir '*') -DestinationPath $outPath -Force
Write-Ok $outPath
Write-Ok 'Extraia o ZIP e execute facilite_plus.exe (mantenha as DLLs na mesma pasta).'
