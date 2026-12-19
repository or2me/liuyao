# Run the Dart/Flutter suite without building the Android-only audio backend on Windows.
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$config = Join-Path $root '.dart_tool/package_config.json'
if (!(Test-Path -LiteralPath $config)) { throw '请先执行 flutter pub get。' }
$package = (Get-Content -Raw -LiteralPath $config | ConvertFrom-Json).packages |
    Where-Object { $_.name -eq 'flutter_soloud' }
$plugin = ([uri]::new([uri]::new($config), $package.rootUri)).LocalPath
$workspace = Join-Path $root ('build/host-tests-' + [guid]::NewGuid().ToString('N'))
$audio = Join-Path $workspace 'audio'
New-Item -ItemType Directory -Path $audio -Force | Out-Null
foreach ($folder in 'lib','test','tool','assets','.agents/skills/liuyao-jiegua') {
    $target = Join-Path $workspace $folder
    New-Item -ItemType Directory -Path (Split-Path $target) -Force | Out-Null
    Copy-Item -LiteralPath (Join-Path $root $folder) -Destination $target -Recurse
}
# Only the plugin's Dart code is needed. Leave the real pub cache and release build untouched.
Copy-Item -LiteralPath (Join-Path $plugin 'pubspec.yaml') -Destination $audio -Force
Copy-Item -LiteralPath (Join-Path $plugin 'lib') -Destination $audio -Recurse -Force
Copy-Item -LiteralPath (Join-Path $plugin 'web') -Destination $audio -Recurse -Force
Copy-Item -LiteralPath (Join-Path $root 'pubspec.yaml'),(Join-Path $root 'pubspec.lock') -Destination $workspace -Force
"dependency_overrides:`n  flutter_soloud:`n    path: audio" |
    Set-Content -LiteralPath (Join-Path $workspace 'pubspec_overrides.yaml') -Encoding utf8
Push-Location $workspace
try {
    flutter pub get --offline
    if ($LASTEXITCODE -ne 0) { throw '依赖准备失败。' }
    flutter test --no-pub --reporter expanded @args
    if ($LASTEXITCODE -ne 0) { throw '回归测试失败。' }
} finally {
    Pop-Location
    if ((Split-Path $workspace) -eq (Join-Path $root 'build') -and (Split-Path $workspace -Leaf) -match '^host-tests-[0-9a-f]{32}$') {
        Remove-Item -LiteralPath $workspace -Recurse -Force
    }
}
