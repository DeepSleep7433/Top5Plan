# One-command "build outputs -> HK public download directory -> in-app update
# announcement" helper for the current Windows workstation.
#
# It does NOT build; run the Windows/Android release builds first:
#   flutter build windows --release
#   powershell -File packaging/windows/stage-release.ps1
#   flutter build apk --release
# then:
#   powershell -File packaging/publish-hk.ps1
[CmdletBinding()]
param(
    [string]$SshHost = 'root@103.145.60.107',
    [string]$SshKey = (Join-Path $HOME '.ssh\hk_103.145.60.107_ed25519'),
    [string]$Notes = 'T5 v1.1.0：默认连接 HK 服务器，修复公网 API 路由，支持应用内更新检查与 Android APK 安全安装。',
    [switch]$SkipPublish
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$pubspec = Get-Content (Join-Path $root 'client\pubspec.yaml') -Raw
if ($pubspec -notmatch '(?m)^version:\s*([0-9]+\.[0-9]+\.[0-9]+)\+([0-9]+)\s*$') {
    throw 'Cannot parse client version from client/pubspec.yaml'
}
$version = $Matches[1]
$windows = Join-Path $root "release\$version\windows\t5-setup-$version-x64.exe"
$apk = Join-Path $root "release\$version\android\t5-plan-android-release-test.apk"
foreach ($f in @($windows, $apk)) {
    if (-not (Test-Path $f)) { throw "Missing release artifact: $f" }
}

$winSha = (Get-FileHash $windows -Algorithm SHA256).Hash.ToLowerInvariant()
$apkSha = (Get-FileHash $apk -Algorithm SHA256).Hash.ToLowerInvariant()
$remoteDir = "/var/www/t5/downloads/$version"
$baseUrl = "https://hmsmiyu.com/t5/dl/$version"

Write-Host "Uploading v$version artifacts to ${SshHost}:$remoteDir"
& ssh -i $SshKey $SshHost "install -d -o caddy -g caddy -m 755 '$remoteDir'"
if ($LASTEXITCODE -ne 0) { throw 'ssh mkdir failed' }
& scp -i $SshKey $windows "${SshHost}:$remoteDir/"
if ($LASTEXITCODE -ne 0) { throw 'scp Windows installer failed' }
& scp -i $SshKey $apk "${SshHost}:$remoteDir/"
if ($LASTEXITCODE -ne 0) { throw 'scp Android APK failed' }

$manifest = @(
    [ordered]@{
        platform = 'windows'
        version = $version
        url = "$baseUrl/t5-setup-$version-x64.exe"
        sha256 = $winSha
        notes = $Notes
        channel = 'stable'
        mandatory = $false
    },
    [ordered]@{
        platform = 'android'
        version = $version
        url = "$baseUrl/t5-plan-android-release-test.apk"
        sha256 = $apkSha
        notes = $Notes
        channel = 'stable'
        mandatory = $false
    }
)
$tmp = Join-Path ([System.IO.Path]::GetTempPath()) "t5-updates-$version.json"
$manifest | ConvertTo-Json -Depth 5 | Set-Content -Path $tmp -Encoding UTF8
& scp -i $SshKey $tmp "${SshHost}:/opt/t5/updates.json"
if ($LASTEXITCODE -ne 0) { throw 'scp update manifest failed' }
Remove-Item -Force $tmp

& ssh -i $SshKey $SshHost "chown -R caddy:caddy '$remoteDir'; find '$remoteDir' -type f -exec chmod 644 {} +; sha256sum '$remoteDir'/*"
if ($LASTEXITCODE -ne 0) { throw 'remote checksum listing failed' }

if (-not $SkipPublish) {
    Write-Host 'Publishing update announcements through t5d...'
    & ssh -i $SshKey $SshHost "python3 /opt/t5/app/deploy/scripts/publish-updates.py /opt/t5/updates.json"
    if ($LASTEXITCODE -ne 0) { throw 'publishing update announcements failed' }
}
Write-Host "windows=$windows sha256=$winSha"
Write-Host "android=$apk sha256=$apkSha"
Write-Host "downloads=$baseUrl"
