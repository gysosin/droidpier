$ErrorActionPreference = 'Stop'

$repositoryDir = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$flutterBin = if ($env:FLUTTER_BIN) { $env:FLUTTER_BIN } else { 'flutter' }
$gradleBin = if ($env:GRADLE_BIN) {
  $env:GRADLE_BIN
} else {
  Join-Path $repositoryDir 'android\gradlew.bat'
}
$scrcpyDir = $env:SCRCPY_DIR
$version = if ($env:OPEN_DEX_VERSION) { $env:OPEN_DEX_VERSION } else { '0.1.0-dev' }

if (-not $scrcpyDir -or
    -not (Test-Path (Join-Path $scrcpyDir 'scrcpy.exe')) -or
    -not (Test-Path (Join-Path $scrcpyDir 'scrcpy-server'))) {
  throw 'SCRCPY_DIR must contain the official scrcpy.exe and scrcpy-server.'
}

& $gradleBin -p (Join-Path $repositoryDir 'android') agentJar ':companion:assembleDebug' test --no-daemon
if ($LASTEXITCODE -ne 0) { throw 'Android build failed.' }

Push-Location (Join-Path $repositoryDir 'apps\desktop')
try {
  & $flutterBin pub get
  if ($LASTEXITCODE -ne 0) { throw 'Flutter dependency resolution failed.' }
  & $flutterBin build windows --release
  if ($LASTEXITCODE -ne 0) { throw 'Flutter Windows build failed.' }
} finally {
  Pop-Location
}

$stageDir = Join-Path ([IO.Path]::GetTempPath()) ("open-android-dex-$([Guid]::NewGuid())")
$bundleDir = Join-Path $stageDir 'open-android-dex'
$distDir = Join-Path $repositoryDir 'dist'
$archivePath = Join-Path $distDir "open-android-dex-windows-x64-$version.tar.gz"

try {
  $resourceDirectories = @(
    (Join-Path $bundleDir 'resources\android')
    (Join-Path $bundleDir 'resources\licenses')
    (Join-Path $bundleDir 'resources\scrcpy')
  )
  New-Item -ItemType Directory -Force -Path $resourceDirectories | Out-Null
  $releaseFiles = Join-Path $repositoryDir 'apps\desktop\build\windows\x64\runner\Release\*'
  Copy-Item -Recurse -Force -Path $releaseFiles -Destination $bundleDir
  $agentJar = Join-Path $repositoryDir 'android\agent\build\outputs\open-dex-agent.jar'
  Copy-Item $agentJar (Join-Path $bundleDir 'resources\android\open-dex-agent.jar')
  $companionApk = Join-Path $repositoryDir 'android\companion\build\outputs\apk\debug\companion-debug.apk'
  Copy-Item $companionApk (Join-Path $bundleDir 'resources\android\companion.apk')
  Copy-Item -Recurse -Force (Join-Path $scrcpyDir '*') (Join-Path $bundleDir 'resources\scrcpy')
  $fontLicense = Join-Path $repositoryDir 'apps\desktop\assets\fonts\OFL.txt'
  Copy-Item $fontLicense (Join-Path $bundleDir 'resources\licenses\OFL-1.1.txt')
  Copy-Item (Join-Path $repositoryDir 'LICENSE'), (Join-Path $repositoryDir 'NOTICE') $bundleDir

  $hashLines = Get-ChildItem -Path $bundleDir -Recurse -File |
    Where-Object Name -ne 'SHA256SUMS' |
    Sort-Object FullName |
    ForEach-Object {
      $relative = [IO.Path]::GetRelativePath($bundleDir, $_.FullName).Replace('\', '/')
      "$((Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLower())  ./$relative"
    }
  [IO.File]::WriteAllLines((Join-Path $bundleDir 'SHA256SUMS'), $hashLines)

  New-Item -ItemType Directory -Force -Path $distDir | Out-Null
  & tar.exe -C $stageDir -czf $archivePath open-android-dex
  if ($LASTEXITCODE -ne 0) { throw 'Archive creation failed.' }
  Write-Host "Created $archivePath"
} finally {
  if (Test-Path -LiteralPath $stageDir) {
    Remove-Item -LiteralPath $stageDir -Recurse -Force
  }
}
