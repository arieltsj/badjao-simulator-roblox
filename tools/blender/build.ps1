# Build one Blender asset script headless: .\tools\blender\build.ps1 test_marker
# Writes tools/blender/exports/<name>.glb and <name>.blend.
param([Parameter(Mandatory = $true)][string]$Name)

$blender = Get-ChildItem "C:\Program Files\Blender Foundation" -Recurse -Filter blender.exe -ErrorAction SilentlyContinue |
    Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
if (-not $blender) { throw "Blender not found under C:\Program Files\Blender Foundation" }

$script = Join-Path $PSScriptRoot "assets\$Name.py"
if (-not (Test-Path $script)) { throw "No asset script: $script" }

& $blender --background --factory-startup --python-exit-code 1 --python $script
exit $LASTEXITCODE
