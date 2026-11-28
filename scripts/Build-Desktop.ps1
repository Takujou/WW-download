param(
    [Parameter(Mandatory)][string]$SourceDirectory,
    [Parameter(Mandatory)][ValidateSet('Pre', 'free')][string]$Branch,
    [Parameter(Mandatory)][string]$OutputDirectory,
    [Parameter(Mandatory)][string]$PublishDirectory,
    [string]$LicensePublicKey,
    [string]$CertificateThumbprint
)
$ErrorActionPreference = 'Stop'
$SourceDirectory = (Resolve-Path -LiteralPath $SourceDirectory).Path
$manifest = [IO.File]::ReadAllText((Join-Path $SourceDirectory 'Cargo.toml'))
$match = [regex]::Match($manifest, '(?ms)^\[workspace\.package\]\s*\r?\nversion\s*=\s*"([^"]+)"')
if (-not $match.Success) { throw 'Workspace version was not found.' }
$version = $match.Groups[1].Value
$channel = $Branch.ToLowerInvariant()
if ($Branch -eq 'free' -and $version -notmatch '^\d+\.\d+\.\d+$') {
    throw "The free branch must contain a stable version, not $version."
}
if ($Branch -eq 'Pre' -and $version -notmatch '^\d+\.\d+\.\d+-pre(?:\.[0-9A-Za-z-]+)*$') {
    throw "The Pre branch must contain a licensed prerelease version, not $version."
}
if ($Branch -eq 'Pre' -and -not $LicensePublicKey) {
    throw 'WINWIDGET_LICENSE_PUBLIC_KEY is required for paid Pre builds.'
}
$OutputDirectory = [IO.Path]::GetFullPath($OutputDirectory)
$PublishDirectory = [IO.Path]::GetFullPath($PublishDirectory)
if (Test-Path -LiteralPath $PublishDirectory) { throw 'Publish directory already exists; use a clean directory.' }
$log = $OutputDirectory + '.log'
$keyFile = $OutputDirectory + '.public-key.txt'
$signing = @{}
if ($CertificateThumbprint) { $signing.CertificateThumbprint = $CertificateThumbprint }
Push-Location $SourceDirectory
try {
    if ($Branch -eq 'Pre') {
        [IO.File]::WriteAllText($keyFile, $LicensePublicKey.Trim())
        & ./packaging/Build-CloudRelease.ps1 -PublicKeyFile $keyFile -OutputDirectory $OutputDirectory -Channel pre @signing *> $log
    } else {
        & ./packaging/Build-FreeRelease.ps1 -OutputDirectory $OutputDirectory @signing *> $log
    }
} catch {
    # Compiler output can contain private source code; only error headers are public.
    if (Test-Path -LiteralPath $log) {
        Select-String -LiteralPath $log -Pattern '^error(\[E\d+\])?:' | Select-Object -First 20 | ForEach-Object { Write-Output $_.Line }
    }
    throw 'Desktop packaging failed. Full logs remain on the ephemeral runner.'
} finally {
    Pop-Location
    if (Test-Path -LiteralPath $keyFile) { Remove-Item -LiteralPath $keyFile -Force }
}

$installer = Join-Path $OutputDirectory "installer\WinWidget-Setup-$version.exe"
$archive = Join-Path $OutputDirectory "WinWidget-$version-x64.zip"
foreach ($file in @($installer, ($installer + '.sha256'), $archive, ($archive + '.sha256'))) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Missing distribution artifact: $([IO.Path]::GetFileName($file))" }
}
New-Item -ItemType Directory -Path $PublishDirectory | Out-Null
$files = @(Get-ChildItem -LiteralPath $OutputDirectory -File | Where-Object { $_.Extension -in @('.zip', '.sha256', '.cer') -or $_.Name -eq 'SIGNING-REPORT.json' })
$files += Get-Item -LiteralPath $installer, ($installer + '.sha256')
$files | Copy-Item -Destination $PublishDirectory
$entries = @(Get-ChildItem -LiteralPath $PublishDirectory -File | Sort-Object Name | ForEach-Object {
    [ordered]@{ name = $_.Name; size = $_.Length; sha256 = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() }
})
$updater = 0
if (Test-Path -LiteralPath (Join-Path $SourceDirectory 'src/services/updates/mod.rs')) { $updater = 1 }
[ordered]@{ channel = $channel; version = $version; built = [DateTime]::UtcNow.ToString('o'); updater = $updater; files = $entries } |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $PublishDirectory 'latest.json') -Encoding utf8
if ($env:GITHUB_OUTPUT) {
    "version=$version" >> $env:GITHUB_OUTPUT
    "channel=$channel" >> $env:GITHUB_OUTPUT
    "dir=$PublishDirectory" >> $env:GITHUB_OUTPUT
}
$entries | ForEach-Object { Write-Output "$($_.name)  $($_.size)" }
