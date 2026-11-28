# Golden Hero - Monster War : Windows x64 release build
# Usage (PowerShell, from anywhere):  powershell -ExecutionPolicy Bypass -File tools\build\build_windows.ps1
# Steps: locate Godot -> import -> smoke test -> export -> verify exe -> secret scan -> ZIP
$ErrorActionPreference = "Stop"
$Root = Resolve-Path (Join-Path $PSScriptRoot "..\..")
Set-Location $Root

# 1) Godot executable (override with $env:GODOT)
$Godot = $env:GODOT
if (-not $Godot) {
    $cands = @(Get-ChildItem -Path (Join-Path $Root "..") -Recurse -Depth 2 -Filter "Godot_v4*_console.exe" -ErrorAction SilentlyContinue)
    if ($cands.Count -gt 0) { $Godot = $cands[0].FullName }
}
if (-not $Godot -or -not (Test-Path $Godot)) { throw "Godot console executable not found. Set `$env:GODOT to its path." }
Write-Host "Godot: $Godot"
& $Godot --version

# 2) Export templates
$ver = (& $Godot --version).Trim() -replace '\.official.*', ''
$tpl = Join-Path $env:APPDATA "Godot\export_templates\$ver\windows_release_x86_64.exe"
if (-not (Test-Path $tpl)) { throw "Export templates missing: $tpl  (Editor > Manage Export Templates > Download)" }

# 3) Import + smoke test
& $Godot --headless --path . --import | Out-Null
& $Godot --headless --path . --fixed-fps 60 -s res://tests/smoke_test.gd
if ($LASTEXITCODE -ne 0) { throw "Smoke test failed ($LASTEXITCODE failures)" }

# 4) Export
$OutDir = Join-Path $Root "builds\GoldenHero"
if (Test-Path $OutDir) { Remove-Item $OutDir -Recurse -Force }
New-Item -ItemType Directory -Force $OutDir | Out-Null
& $Godot --headless --path . --export-release "Windows Desktop" "builds/GoldenHero/GoldenHero.exe"
if (-not (Test-Path "$OutDir\GoldenHero.exe")) { throw "Export failed" }

# 5) Docs into the package
Copy-Item docs\HUONG_DAN_CHOI.txt, docs\README.txt, docs\CREDITS.txt, docs\CHANGELOG.txt $OutDir
Copy-Item assets\fonts\*-OFL.txt $OutDir

# 6) Verify the exported game boots (headless, 10 s)
$ErrorActionPreference = "Continue"
$runlog = (cmd /c "`"$OutDir\GoldenHero.console.exe`" --headless --quit-after 600 2>&1") -join "`n"
$ErrorActionPreference = "Stop"
if ($runlog -match "SCRIPT ERROR|Parse Error") { Write-Host $runlog; throw "Exported build reported script errors" }
Write-Host "Exported build boots OK (headless)."

# 7) Secret scan (no API key / .env in the package)
foreach ($f in Get-ChildItem $OutDir -Recurse -File) {
    if (Select-String -Path $f.FullName -Pattern "sk-proj", "OPENAI_API_KEY=" -SimpleMatch -Quiet) { throw "Secret-like string found in $($f.Name)" }
}

# 8) ZIP
$Zip = Join-Path $Root "builds\GoldenHero_V1.0_Windows_x64.zip"
if (Test-Path $Zip) { Remove-Item $Zip -Force }
Compress-Archive -Path $OutDir -DestinationPath $Zip
Write-Host "OK -> $Zip"
