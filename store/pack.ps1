# Pack zips for JoyProxy. Chrome Web Store uploads the zip.
# Do not write a .pem inside this extension folder. Chrome warns if an unpacked
# extension directory contains a private key.
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$manifestPath = Join-Path $root "manifest.json"
$version = (Get-Content $manifestPath -Raw | ConvertFrom-Json).version
$utf8 = New-Object System.Text.UTF8Encoding $false

function Get-ChromeExe {
  $candidates = @(
    "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "${env:LocalAppData}\Google\Chrome\Application\chrome.exe"
  )
  foreach ($p in $candidates) {
    if (Test-Path $p) { return $p }
  }
  throw "Google Chrome not found (needed to build .crx)."
}

function Stage-Extension($stage, $keepKey) {
  if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
  New-Item -ItemType Directory -Path $stage | Out-Null

  $manifest = Get-Content $manifestPath -Raw | ConvertFrom-Json
  if (-not $keepKey -and $manifest.PSObject.Properties.Name -contains "key") {
    $manifest.PSObject.Properties.Remove("key")
  }
  $manifestJson = $manifest | ConvertTo-Json -Depth 20
  [System.IO.File]::WriteAllText((Join-Path $stage "manifest.json"), $manifestJson + [Environment]::NewLine, $utf8)
  Copy-Item (Join-Path $root "src") (Join-Path $stage "src") -Recurse
}

function Write-Zip($stage, $out, $keepKey) {
  Stage-Extension $stage $keepKey
  if (Test-Path $out) { Remove-Item $out -Force }
  Compress-Archive -Path (Join-Path $stage "*") -DestinationPath $out -CompressionLevel Optimal
  Remove-Item $stage -Recurse -Force
  Write-Host "Wrote $out"
  Get-Item $out | Select-Object FullName, Length, LastWriteTime
}

function Write-Crx($stage, $out, $keepKey) {
  Stage-Extension $stage $keepKey
  $chrome = Get-ChromeExe
  Remove-Item "$stage.crx", "$stage.pem" -Force -ErrorAction SilentlyContinue
  if (Test-Path $out) { Remove-Item $out -Force }

  & $chrome --no-message-box --pack-extension="$stage" | Out-Null
  if (Test-Path "$stage.pem") { Remove-Item "$stage.pem" -Force }

  if (-not (Test-Path "$stage.crx")) {
    Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
    throw "Chrome did not produce $stage.crx"
  }
  Move-Item "$stage.crx" $out -Force
  Remove-Item $stage -Recurse -Force
  Write-Host "Wrote $out"
  Get-Item $out | Select-Object FullName, Length, LastWriteTime
}

Write-Zip (Join-Path $env:TEMP "joyproxy-extension-store") (Join-Path $PSScriptRoot "joyproxy-extension-$version.zip") $false
Write-Zip (Join-Path $env:TEMP "joyproxy-extension-dev") (Join-Path $PSScriptRoot "joyproxy-extension-$version-unpacked.zip") $true
Copy-Item (Join-Path $PSScriptRoot "joyproxy-extension-$version-unpacked.zip") (Join-Path $PSScriptRoot "joyproxy-extension-unpacked.zip") -Force
Write-Host "Wrote $(Join-Path $PSScriptRoot 'joyproxy-extension-unpacked.zip') (copy for GitHub latest/download)"

# Store listing package (no manifest key) — same contents as the zip Google Web Store expects.
Write-Crx (Join-Path $env:TEMP "joyproxy-crx-store") (Join-Path $PSScriptRoot "joyproxy-extension-$version.crx") $false
