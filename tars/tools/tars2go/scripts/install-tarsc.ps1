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
if (!$Assets -and !$mirror -and $version -match '-dev') {
    $parent = Split-Path $PSScriptRoot
    for ($i=0; $i -lt 4 -and $parent; $i++) {
        $parent = Split-Path $parent
        if (!$parent) { break }
        $local = Join-Path $parent 'protoc\dist'
        if (Test-Path -LiteralPath (Join-Path $local $name)) { $Assets = $local; break }
    }
}
if (!$Assets -and !$mirror -and (Test-Path -LiteralPath (Join-Path (Split-Path $PSScriptRoot) $name))) {
    $Assets = Split-Path $PSScriptRoot
}
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([Guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $tmp | Out-Null
try {
    $zip = Join-Path $tmp 'archive.zip'
    if ($Assets) {
        Copy-Item -LiteralPath (Join-Path $Assets $name) -Destination $zip
    } else {
        if ($env:TARSC_OFFLINE -eq '1' -or (!$mirror -and $version -match '-dev')) {
            throw "Offline or unpublished version. Use -Assets DIRECTORY containing $name"
        }
        $url = if ($mirror) {
            "$($mirror.TrimEnd('/'))/v$version/$name"
        } else {
            "https://maven.cnb.cool/tarsyun/tarsc/-/packages/tars/tarsc/$version/tarsc-$version-$platform.zip"
        }
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $zip -TimeoutSec 120
    }
    if ((Get-TarscSha256 $zip) -ne $entry.sha256) { throw "ZIP SHA256 mismatch for $name" }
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
