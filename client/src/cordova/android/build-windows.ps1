param(
  [string]$AndroidSdk = 'E:\Android\SDK',
  [string]$JdkHome = 'C:\Program Files\Eclipse Adoptium\jdk-17.0.16.8-hotspot',
  [string]$GoHome = 'E:\Android\go',
  [string]$GitHome = 'C:\Program Files\Git',
  [switch]$Install,
  [string]$Device = 'emulator-5554'
)

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..')).Path
$clientRoot = Join-Path $repoRoot 'client'
$outputRoot = Join-Path $repoRoot 'output\client'
$androidOutput = Join-Path $outputRoot 'android'
$goBin = Join-Path $outputRoot 'bin'
$bash = Join-Path $GitHome 'bin\bash.exe'
$goExe = Join-Path $GoHome 'bin\go.exe'
$gradle = Join-Path $clientRoot 'platforms\android\gradlew.bat'
$apk = Join-Path $clientRoot 'platforms\android\app\build\outputs\apk\debug\app-debug.apk'

foreach ($requiredPath in @($AndroidSdk, $JdkHome, $bash, $goExe, $gradle)) {
  if (-not (Test-Path $requiredPath)) {
    throw "Required Android build path does not exist: $requiredPath"
  }
}

$env:ANDROID_HOME = $AndroidSdk
$env:ANDROID_SDK_ROOT = $AndroidSdk
$env:ANDROID_NDK = Join-Path $AndroidSdk 'ndk\28.2.13676358'
$env:JAVA_HOME = $JdkHome
$env:PATH = "$GoHome\bin;$goBin;$GitHome\usr\bin;$AndroidSdk\platform-tools;$JdkHome\bin;$env:PATH"

Push-Location $repoRoot
try {
  npm run action client/web/build
  if ($LASTEXITCODE -ne 0) { throw 'Web bundle build failed.' }

  $webAssets = Join-Path $clientRoot 'www'
  $androidAssets = Join-Path $clientRoot 'platforms\android\app\src\main\assets\www'
  if (-not (Test-Path $androidAssets)) {
    throw "Cordova Android assets are missing. Prepare the Android platform first; see README.md."
  }
  Copy-Item (Join-Path $webAssets '*') $androidAssets -Recurse -Force

  New-Item -ItemType Directory -Force -Path $androidOutput | Out-Null
  $configureScript = Join-Path $clientRoot 'build\configure_android.sh'
  & $bash -lc "cd '$($repoRoot -replace '\\','/')' && ./$($configureScript.Substring($repoRoot.Length + 1) -replace '\\','/')" |
    Set-Content -Encoding ascii (Join-Path $androidOutput '.env')
  if ($LASTEXITCODE -ne 0) { throw 'Android SDK environment configuration failed.' }

  $aarDir = Join-Path $androidOutput 'org\getoutline\client\tun2socks\0.0.1'
  New-Item -ItemType Directory -Force -Path $aarDir | Out-Null
  $aarPath = Join-Path $aarDir 'tun2socks-0.0.1.aar'
  $repoUnix = $repoRoot -replace '\\','/'
  $goHomeUnix = "/$($GoHome.Substring(0,1).ToLower())$($GoHome.Substring(2) -replace '\\','/')"
  $goBinUnix = (Join-Path $outputRoot 'bin' | ForEach-Object { $_ -replace '\\','/' })
  $aarUnix = $aarPath -replace '\\','/'
  & $goExe build -o $goBin golang.org/x/mobile/cmd/gomobile golang.org/x/mobile/cmd/gobind
  if ($LASTEXITCODE -ne 0) { throw 'Building gomobile and gobind failed.' }
  $toolPath = "${goBinUnix}:${goHomeUnix}/bin"
  & $bash -lc "export PATH='$toolPath':`$PATH && GODEBUG=gotypesalias=0 '$goBinUnix/gomobile.exe' init"
  if ($LASTEXITCODE -ne 0) { throw 'gomobile init failed.' }

  $gomobileCommand = "cd '$repoUnix' && export PATH='$toolPath':`$PATH && GODEBUG=gotypesalias=0 CGO_CFLAGS='-fstack-protector-strong -g' '$goBinUnix/gomobile.exe' bind -ldflags='-extldflags=-Wl,-z,max-page-size=16384' -target=android -androidapi 29 -o '$aarUnix' ./client/go/outline/platerrors ./client/go/outline/tun2socks ./client/go/outline"
  & $bash -lc $gomobileCommand
  if ($LASTEXITCODE -ne 0) { throw 'Go tun2socks Android AAR build failed.' }

  @'
<?xml version="1.0" encoding="UTF-8"?>
<project xsi:schemaLocation="http://maven.apache.org/POM/4.0.0 http://maven.apache.org/xsd/maven-4.0.0.xsd" xmlns="http://maven.apache.org/POM/4.0.0" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <modelVersion>4.0.0</modelVersion>
  <groupId>org.getoutline.client</groupId>
  <artifactId>tun2socks</artifactId>
  <version>0.0.1</version>
  <packaging>aar</packaging>
</project>
'@ | Set-Content -Encoding ascii (Join-Path $aarDir 'tun2socks-0.0.1.pom')

  Push-Location (Join-Path $clientRoot 'platforms\android')
  try {
    .\gradlew.bat --include-build=../../src/cordova/android/OutlineAndroidLib assembleDebug
    if ($LASTEXITCODE -ne 0) { throw 'Android debug APK build failed.' }
  } finally {
    Pop-Location
  }

  if (-not (Test-Path $apk)) { throw "Gradle succeeded but APK is missing: $apk" }
  Write-Host "Built APK: $apk"

  if ($Install) {
    & (Join-Path $AndroidSdk 'platform-tools\adb.exe') -s $Device install -r -d $apk
    if ($LASTEXITCODE -ne 0) { throw "APK install failed on $Device." }
    & (Join-Path $AndroidSdk 'platform-tools\adb.exe') -s $Device shell monkey -p org.outline.android.client 1
    if ($LASTEXITCODE -ne 0) { throw "Could not launch Outline on $Device." }
  }
} finally {
  Pop-Location
}