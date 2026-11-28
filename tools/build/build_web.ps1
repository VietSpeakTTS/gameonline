# Golden Hero - Monster War : HTML5 (Web) build
# Usage (PowerShell, from anywhere):  powershell -ExecutionPolicy Bypass -File tools\build\build_web.ps1
# Output: builds\GoldenHero_Web\index.html (+ .wasm/.pck/.js) and builds\GoldenHero_V1.0_Web.zip
# Single-threaded export -> runs on any static host (itch.io, GitHub Pages, Netlify) without COOP/COEP headers.
# Local test: cd builds\GoldenHero_Web; python -m http.server 8000  -> open http://localhost:8000
$ErrorActionPreference = "Stop"
$Root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
Set-Location $Root

$Godot = $env:GODOT
if (-not $Godot) {
    $cands = @(Get-ChildItem -Path (Join-Path $Root "..") -Recurse -Depth 2 -Filter "Godot_v4*_console.exe" -ErrorAction SilentlyContinue)
    if ($cands.Count -gt 0) { $Godot = $cands[0].FullName }
}
if (-not $Godot -or -not (Test-Path $Godot)) { throw "Godot console executable not found. Set `$env:GODOT to its path." }

$ver = (& $Godot --version).Trim() -replace '\.official.*', ''
$tpl = Join-Path $env:APPDATA "Godot\export_templates\$ver\web_nothreads_release.zip"
if (-not (Test-Path $tpl)) { throw "Web export template missing: $tpl  (Editor > Manage Export Templates > Download)" }

& $Godot --headless --path . --import | Out-Null
& $Godot --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd
if ($LASTEXITCODE -ne 0) { throw "Smoke test failed ($LASTEXITCODE failures)" }

$OutDir = Join-Path $Root "builds\GoldenHero_Web"
if (Test-Path $OutDir) { Remove-Item $OutDir -Recurse -Force }
New-Item -ItemType Directory -Force $OutDir | Out-Null
& $Godot --headless --path . --export-release "Web" "builds/GoldenHero_Web/index.html" | Out-Null
foreach ($f in "index.html", "index.wasm", "index.pck", "index.js") {
    if (-not (Test-Path "$OutDir\$f")) { throw "Export failed: $f missing" }
}

foreach ($f in Get-ChildItem $OutDir -Recurse -File) {
    if (Select-String -Path $f.FullName -Pattern "sk-proj", "OPENAI_API_KEY=" -SimpleMatch -Quiet) { throw "Secret-like string found in $($f.Name)" }
}

# itch.io wants index.html at the ZIP root -> zip the folder contents, not the folder
$Zip = Join-Path $Root "builds\GoldenHero_V1.0_Web.zip"
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path "$OutDir\*" -DestinationPath $Zip
Write-Host "OK -> $Zip"
