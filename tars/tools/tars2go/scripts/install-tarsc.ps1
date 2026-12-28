[CmdletBinding()]
param([switch]$Resolve, [switch]$Ensure, [string]$Assets)
if (($Ensure -and $Resolve) -or ($Assets -and ($Resolve -or $Ensure))) {
    throw 'Use only one of -Ensure, -Resolve or -Assets DIRECTORY'
}
$ErrorActionPreference = 'Stop'
$lock = Join-Path (Split-Path $PSScriptRoot) 'tarsc.lock'
$spec = Get-Content -LiteralPath $lock -Raw | ConvertFrom-Json
$arch = $env:PROCESSOR_ARCHITEW6432
if (!$arch) { $arch = $env:PROCESSOR_ARCHITECTURE }
$platform = "windows-$($arch.ToLowerInvariant())"
$entry = $spec.platforms.$platform
$version = $spec.version
$name = "tarsc-v$version-$platform.zip"
if ($version -notmatch '^\d+\.\d+\.\d+(-[A-Za-z0-9.-]+)?$' -or
    $entry.file -cne $name -or $entry.sha256 -notmatch '^[a-f0-9]{64}$' -or
    $entry.binary_sha256 -notmatch '^[a-f0-9]{64}$') { throw "Invalid $platform entry in $lock" }
# Windows PowerShell may inherit a PowerShell Core module path without Get-FileHash.
function Get-TarscSha256([string]$Path) {
    $stream = [IO.File]::OpenRead($Path)
    try {
        $hasher = [Security.Cryptography.SHA256]::Create()
        try { return [BitConverter]::ToString($hasher.ComputeHash($stream)).Replace('-', '') }
        finally { $hasher.Dispose() }
    } finally { $stream.Dispose() }
}
function Test-Compiler([string]$Path) {
    return ($Path -and (Test-Path -LiteralPath $Path -PathType Leaf) -and
        (Get-TarscSha256 $Path) -eq $entry.binary_sha256)
}
$tool = $env:TARSC_EXECUTABLE
if (!$tool) { $tool = $env:TARSC_BIN }
if ($tool) {
    if ($env:TARSC_BIN -and $env:TARSC_BIN -ne $tool) { throw 'Conflicting TARSC_EXECUTABLE and TARSC_BIN' }
    if ($tool -notmatch '^(?:[a-z]:[\\/]|\\\\)' -or !(Test-Compiler $tool)) {
        throw "Invalid override or SHA256 mismatch at $tool. Fix or unset TARSC_EXECUTABLE/TARSC_BIN"
    }
    return $tool
}
$cmd = Get-Command tarsc.exe -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
if ($cmd -and (Test-Compiler $cmd.Source)) { return $cmd.Source }
$cache = $env:TARSC_CACHE_DIR
if (!$cache) { $cache = Join-Path $env:USERPROFILE '.tars\versions' }
$dest = [IO.Path]::GetFullPath((Join-Path $cache "$version\$platform\$($entry.binary_sha256)\tarsc.exe"))
if (Test-Compiler $dest) { return $dest }
if ($Resolve -or ($Ensure -and $env:TARSC_AUTO_INSTALL -eq '0')) {
    [Console]::Error.WriteLine("Missing tarsc $version ($platform). Install it and retry the build.")
    $quoted = $PSCommandPath.Replace("'", "''")
    [Console]::Error.WriteLine("  & '$quoted'")
    exit 1
}
$mirror = $env:TARSC_MIRROR
$cnbName = "tarsc-$version-$platform.zip"
$cnbUrl = "https://maven.cnb.cool/tarsyun/tarsc/-/packages/tars/tarsc/$version/$cnbName"
function Stop-TarscInstall([string]$Reason) {
    $hint = if ($version -match '-dev') {
        "Obtain $name from the matching development build."
    } else {
        "Download on a connected machine:`n  $cnbUrl"
    }
    $manual = if ($env:TARSC_GO_LAUNCHER -eq '1') {
        "tars2go --install-tarsc --assets 'C:\Tars\assets'"
    } else {
        $quoted = $PSCommandPath.Replace("'", "''")
        "& '$quoted' -Assets 'C:\Tars\assets'"
    }
    [Console]::Error.WriteLine("Failed to install tarsc $version ($platform).`nReason: $Reason")
    if ($env:TARSC_ASSETS_DIR -and !$Assets) {
        [Console]::Error.WriteLine("Local directory: $env:TARSC_ASSETS_DIR")
    }
    [Console]::Error.WriteLine(@"
$hint
Copy the ZIP to a local directory as $name or $cnbName.
Set TARSC_ASSETS_DIR and retry the build:
  `$env:TARSC_ASSETS_DIR = 'C:\Tars\assets'
Or install manually before retrying:
  $manual
For online builds, check the network or configure TARSC_MIRROR (v$version/$name).
"@)
    exit 1
}
function Find-TarscZip([string]$Directory) {
    foreach ($file in @($name, $cnbName)) {
        $path = [IO.Path]::Combine($Directory, $file)
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
}
$localZip = $null
if ($Assets) {
    $localZip = Find-TarscZip $Assets
    if (!$localZip) { Stop-TarscInstall "Missing $name in $Assets" }
} elseif ($env:TARSC_ASSETS_DIR) {
    $localZip = Find-TarscZip $env:TARSC_ASSETS_DIR
}
if (!$localZip -and !$mirror -and $version -match '-dev') {
    $parent = Split-Path $PSScriptRoot
    for ($i=0; $i -lt 4 -and $parent; $i++) {
        $parent = Split-Path $parent
        if (!$parent) { break }
        $localZip = Find-TarscZip (Join-Path $parent 'protoc\dist')
        if ($localZip) { break }
    }
}
if (!$localZip -and !$mirror) {
    $localZip = Find-TarscZip (Split-Path $PSScriptRoot)
}
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'archive.zip'
    if ($localZip) {
        try { Copy-Item -LiteralPath $localZip -Destination $zip }
        catch { Stop-TarscInstall "Cannot read $localZip. $($_.Exception.Message)" }
    } else {
        if ($env:TARSC_OFFLINE -eq '1') { Stop-TarscInstall "Offline (TARSC_OFFLINE=1). No local ZIP found." }
        if (!$mirror -and $version -match '-dev') { Stop-TarscInstall "Unpublished build. No local ZIP found." }
        $url = if ($mirror) { "$($mirror.TrimEnd('/'))/v$version/$name" } else { $cnbUrl }
        try { Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip -TimeoutSec 120 }
        catch { Stop-TarscInstall "Download failed. $($_.Exception.Message)" }
    }
    if ((Get-TarscSha256 $zip) -ne $entry.sha256) {
        $source = if ($localZip) { $localZip } else { $name }
        Stop-TarscInstall "ZIP SHA256 mismatch: $source"
    }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($zip)
    $exe = Join-Path $tmp 'tarsc.exe'
    try {
        if ($archive.Entries.Count -ne 1 -or $archive.Entries[0].FullName -cne 'tarsc.exe') { throw 'Invalid archive contents' }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($archive.Entries[0], $exe)
    } finally { $archive.Dispose() }
    if (!(Test-Compiler $exe)) { throw 'Executable SHA256 mismatch' }
    & $exe share --lock $lock | Out-Null
    if ($LASTEXITCODE -ne 0 -or !(Test-Compiler $dest)) { throw "Cannot install into $cache" }
    [Console]::Error.WriteLine("Installed tarsc $version at $dest.")
    return $dest
} finally { Remove-Item -Recurse -Force -LiteralPath $tmp }
