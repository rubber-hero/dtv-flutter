param(
  [switch]$SplitPerAbi,
  [switch]$Debug
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
  Write-Host "未检测到 Flutter SDK。" -ForegroundColor Red
  Write-Host "选项 1：安装 Flutter 3.24+、JDK 17 和 Android SDK 后重新运行此脚本。"
  Write-Host "选项 2：直接把仓库推送到 GitHub，在 Actions 中一键云端生成 APK（见 README.md）。"
  exit 1
}

Push-Location $PSScriptRoot
try {
  Write-Host "==> flutter pub get" -ForegroundColor Cyan
  flutter pub get

  Write-Host "==> flutter analyze" -ForegroundColor Cyan
  flutter analyze

  $buildArgs = @("build", "apk")
  if ($Debug) {
    $buildArgs += "--debug"
  } else {
    $buildArgs += "--release"
  }
  if ($SplitPerAbi) {
    $buildArgs += "--split-per-abi"
  }

  Write-Host "==> flutter $($buildArgs -join ' ')" -ForegroundColor Cyan
  flutter @buildArgs

  Write-Host ""
  Write-Host "构建完成！APK 输出目录：" -ForegroundColor Green
  Write-Host (Join-Path $PSScriptRoot "build\app\outputs\flutter-apk") -ForegroundColor Yellow
} finally {
  Pop-Location
}
