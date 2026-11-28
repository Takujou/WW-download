param(
    [Parameter(Mandatory)][string]$SourceDirectory,
    [Parameter(Mandatory)][ValidateSet('pro', 'Pre', 'free')][string]$Branch,
    [string]$Version,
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
$sourceVersion = $match.Groups[1].Value
if ([string]::IsNullOrWhiteSpace($Version)) { $Version = $sourceVersion }
$versionPattern = '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-pre(?:\.[0-9A-Za-z-]+)*)?$'
if ($Version -notmatch $versionPattern) { throw 'Package version must be a stable SemVer or a legacy -pre version.' }
$sourceBranch = & git -C $SourceDirectory branch --show-current
if ($LASTEXITCODE -ne 0 -or $sourceBranch -ne $Branch) {
    throw 'The source checkout must use the selected free/pro branch.'
}
$paid = $Branch -ne 'free'
# Existing clients and cloud leases use pre as the paid channel identifier.
$channel = if ($paid) { 'pre' } else { 'free' }
if ($Branch -eq 'free' -and $Version -notmatch '^\d+\.\d+\.\d+$') {
    throw "The free edition requires a stable version, not $Version."
}
if ($paid -and -not $LicensePublicKey) {
    throw 'WINWIDGET_LICENSE_PUBLIC_KEY is required for Pro builds.'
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
    if ($Version -ne $sourceVersion) {
        if (-not $env:GITHUB_ACTIONS -or $env:GITHUB_ACTIONS -ne 'true') {
            throw 'Version overrides are supported only in the ephemeral Actions source checkout.'
        }
        & cargo fetch --locked *> $log
        if ($LASTEXITCODE -ne 0) { throw 'Locked source dependencies could not be prepared for the version override.' }
        $versionEntry = [regex]::Match($match.Value, '"([^"]+)"')
        $offset = $match.Index + $versionEntry.Groups[1].Index
        $manifest = $manifest.Remove($offset, $sourceVersion.Length).Insert($offset, $Version)
        [IO.File]::WriteAllText((Join-Path $SourceDirectory 'Cargo.toml'), $manifest)
        & cargo update --workspace --offline *> $log
        if ($LASTEXITCODE -ne 0) { throw 'The source lockfile could not be synchronized with the package version.' }
    }
    if ($paid) {
        [IO.File]::WriteAllText($keyFile, $LicensePublicKey.Trim())
        & ./packaging/Build-CloudRelease.ps1 -PublicKeyFile $keyFile -OutputDirectory $OutputDirectory -Channel pro @signing *> $log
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
[ordered]@{ channel = $channel; edition = $(if ($paid) { 'pro' } else { 'free' }); version = $version; built = [DateTime]::UtcNow.ToString('o'); updater = $updater; files = $entries } |
    ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $PublishDirectory 'latest.json') -Encoding utf8
if ($env:GITHUB_OUTPUT) {
    "version=$version" >> $env:GITHUB_OUTPUT
    "channel=$channel" >> $env:GITHUB_OUTPUT
    "dir=$PublishDirectory" >> $env:GITHUB_OUTPUT
}
$entries | ForEach-Object { Write-Output "$($_.name)  $($_.size)" }
