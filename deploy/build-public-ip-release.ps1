param(
  [Parameter(Mandatory = $true)]
  [string]$PublicIp
)

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$flutterBin = "C:\Users\admin\develop\flutter_windows_3.41.5-stable\flutter\bin\flutter.bat"
$apiBaseUrl = "http://$PublicIp/api"
$releaseApk = Join-Path $repoRoot "mobile\build\app\outputs\flutter-apk\app-release.apk"
$publishApk = Join-Path $repoRoot "deploy\www\downloads\jileme.apk"
$rootApk = Join-Path $repoRoot "jileme.APK"

$env:JAVA_HOME = "D:\Program Files\Android\Android Studio\jbr"
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"

Push-Location (Join-Path $repoRoot "mobile")
try {
  & $flutterBin build apk --release --target-platform android-arm64 --dart-define="API_BASE_URL=$apiBaseUrl"
  Copy-Item $releaseApk $publishApk -Force
  Copy-Item $releaseApk $rootApk -Force
}
finally {
  Pop-Location
}
