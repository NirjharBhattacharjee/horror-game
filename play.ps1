# Play the game from source on Windows: play.bat, or play.ps1 [godot args]
# Downloads the official Godot build once into %LOCALAPPDATA%\godot and checks its SHA-512.
# Uses $env:GODOT if set.
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue' # the progress bar makes Invoke-WebRequest very slow
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 'Tls12'

$Version = '4.7.2-stable'
$Zip = "Godot_v${Version}_win64.exe.zip"
$Sha512 = '83decd58fdf67b9d657958a1ae6bf1929c20785315a81effe245874cdc57acb709bf868e00778a96984338c1b29dafdb453c6847747694621c6ecf5da2259993'

$Godot = $env:GODOT
if (-not $Godot) {
  $Dir = Join-Path $env:LOCALAPPDATA "godot\$Version"
  # The console build waits for the game and prints its log in this window.
  $Godot = Join-Path $Dir "Godot_v${Version}_win64_console.exe"
  if (-not (Test-Path -LiteralPath $Godot)) {
    $Tmp = "$Dir.tmp.$PID" # same folder, so the move is a rename
    New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
    try {
      Write-Host "play: downloading $Zip"
      Invoke-WebRequest -UseBasicParsing -OutFile "$Tmp\$Zip" `
        "https://github.com/godotengine/godot/releases/download/$Version/$Zip"
      if ((Get-FileHash -Algorithm SHA512 -LiteralPath "$Tmp\$Zip").Hash -ne $Sha512) {
        throw "play: SHA-512 mismatch for $Zip"
      }
      # Unzip beside the download and move it in whole, so an interrupted run
      # never leaves a half-extracted build in the cache.
      Expand-Archive -LiteralPath "$Tmp\$Zip" -DestinationPath "$Tmp\out"
      if (Test-Path -LiteralPath $Dir) { Remove-Item -LiteralPath $Dir -Recurse -Force }
      Move-Item -LiteralPath "$Tmp\out" -Destination $Dir
    } finally {
      Remove-Item -LiteralPath $Tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
  }
}

Set-Location -LiteralPath $PSScriptRoot
# Import every time, so assets that changed since the last pull are picked up.
& $Godot --path . --headless --import --quit
if ($LASTEXITCODE) { exit $LASTEXITCODE }
& $Godot --path . @args
exit $LASTEXITCODE
