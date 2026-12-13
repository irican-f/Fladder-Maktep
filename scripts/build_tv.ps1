# Builds the web app and packages it for LG webOS (.ipk) and Samsung Tizen (.wgt) into build\tv (-OutDir).
# Version comes from pubspec.yaml; tv\ holds templates (version 0.0.0 is replaced at build time).
# Needs: fvm, ares CLI (npm i -g @webos-tools/cli), Tizen Studio CLI with an active security profile.
param(
    [switch]$SkipBuild,
    [string]$TizenProfile = 'samsung',
    [string]$WebDir = 'build\web',
    [string]$OutDir = 'build\tv'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$web = Join-Path $root $WebDir
$out = Join-Path $root $OutDir
# Both stores want X.Y.Z, so the pubspec build number is dropped.
$version = [regex]::Match((Get-Content (Join-Path $root 'pubspec.yaml') -Raw), '(?m)^version:\s*(\d+\.\d+\.\d+)').Groups[1].Value
if (-not $version) { throw 'No X.Y.Z version in pubspec.yaml' }

if (-not $SkipBuild) {
    Push-Location $root
    fvm flutter build web --release --no-web-resources-cdn -o $web
    if ($LASTEXITCODE) { throw 'flutter build web failed' }
    Pop-Location
}

# Must fail when the folder is locked (e.g. the webOS Simulator running it): a leftover would nest the build inside.
if (Test-Path $out) { Remove-Item $out -Recurse -Force }

foreach ($target in 'webos', 'tizen') {
    $app = Join-Path $out $target
    Copy-Item $web $app -Recurse
    # Packaged apps load from file://, so the base must be relative.
    $index = Join-Path $app 'index.html'
    $html = (Get-Content $index -Raw) -replace '<base href="/">', '<base href="./">'
    $tvScripts = '<script src="tv.js"></script>'
    if ($target -eq 'tizen') {
        # AVPlay comes from webapis.js, and draws on a plane behind the page, so the page must be transparent.
        $tvScripts = '<script src="$WEBAPIS/webapis/webapis.js"></script>' + $tvScripts
        $html = $html -replace '</head>', '<style>html,body{background:transparent}</style></head>'
    }
    $html.Replace('<script src="flutter_bootstrap.js"', $tvScripts + '<script src="flutter_bootstrap.js"') |
        Set-Content $index -NoNewline
    Copy-Item (Join-Path $root 'tv\tv.js') $app
    Copy-Item (Join-Path $root "tv\$target\*") $app
    # TV packages bundle no server, Seerr or JellyBot, and never config.local.json (private tokens): the user
    # sets them in the app, which also lets the same package go to the stores.
    $config = Join-Path $app 'assets\config'
    Remove-Item (Join-Path $config 'config.local.json') -ErrorAction SilentlyContinue
    '{"baseUrl":null,"seerrBaseUrl":null,"seerrHeader":null,"jellybotBaseUrl":null,"jellybotAccessTokenId":null,"jellybotAccessToken":null}' |
        Set-Content (Join-Path $config 'config.json') -NoNewline
}

$appinfo = Join-Path $out 'webos\appinfo.json'
(Get-Content $appinfo -Raw) -replace '"version":\s*"[^"]*"', "`"version`": `"$version`"" | Set-Content $appinfo -NoNewline
$config = Join-Path $out 'tizen\config.xml'
(Get-Content $config -Raw) -replace '(<widget[^>]*\sversion=")[^"]*', "`${1}$version" | Set-Content $config -NoNewline

# webOS wants an 80x80 icon and a 130x130 largeIcon; resized from the 512 so they follow it.
Add-Type -AssemblyName System.Drawing
$source = [System.Drawing.Image]::FromFile((Join-Path $web 'icons\Icon-512.png'))
foreach ($icon in @{ 'icon.png' = 80; 'largeIcon.png' = 130 }.GetEnumerator()) {
    $bitmap = [System.Drawing.Bitmap]::new($icon.Value, $icon.Value)
    $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
    $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $graphics.DrawImage($source, 0, 0, $icon.Value, $icon.Value)
    $bitmap.Save((Join-Path $out "webos\$($icon.Key)"), [System.Drawing.Imaging.ImageFormat]::Png)
    $graphics.Dispose()
    $bitmap.Dispose()
}
$source.Dispose()

ares-package (Join-Path $out 'webos') -o $out
if ($LASTEXITCODE) { throw 'ares-package failed' }

tizen package -t wgt -s $TizenProfile -- (Join-Path $out 'tizen')
if ($LASTEXITCODE) { throw 'tizen package failed' }
# tizen install fails on file names with spaces.
Move-Item (Join-Path $out 'tizen\*.wgt') (Join-Path $out 'CineMaktep.wgt')

Get-ChildItem $out -File | Select-Object Name, Length
