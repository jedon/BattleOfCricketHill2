# Download USGS 3DEP and bake Cricket Hill DEM heightmap for Godot.
$ErrorActionPreference = "Stop"
$ScriptsDir = $PSScriptRoot
$Root = Resolve-Path (Join-Path $ScriptsDir "..")
$Venv = Join-Path $Root ".venv-dem"
$Out = Join-Path $Root "assets\dem\cricket_hill"
$Req = Join-Path $ScriptsDir "dem\requirements.txt"
$Py = Join-Path $ScriptsDir "dem\import_usgs_dem.py"

Write-Host "Project root: $Root"
if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    throw "python not found on PATH"
}

if (-not (Test-Path $Venv)) {
    Write-Host "Creating venv at $Venv"
    python -m venv $Venv
}

$Pip = Join-Path $Venv "Scripts\pip.exe"
$Python = Join-Path $Venv "Scripts\python.exe"
& $Pip install --upgrade pip
& $Pip install -r $Req
New-Item -ItemType Directory -Force -Path $Out | Out-Null
& $Python $Py --out $Out --res 10 --dem-res 10
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "DEM bake complete: $Out"
