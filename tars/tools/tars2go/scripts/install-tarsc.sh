#!/bin/sh
# With --resolve this is a strictly local, read-only build helper.
set -eu
fail() { printf '%s\n' "$*" >&2; exit 1; }
here=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
lock=$here/../tarsc.lock
assets=
resolve=0
case $#:${1-} in
    0:) ;;
    1:--resolve) resolve=1 ;;
    1:--ensure) if [ "${TARSC_AUTO_INSTALL:-1}" = 0 ]; then resolve=1; fi ;;
    2:--assets) assets=$2; [ -d "$assets" ] || fail "Missing assets directory: $assets" ;;
    *) fail "Usage: sh $0 [--ensure | --resolve | --assets DIRECTORY]" ;;
esac
case $(uname -s) in
    Darwin) os=darwin ;;
    Linux) os=linux ;;
    *) fail "Unsupported host. On Windows run scripts/install-tarsc.ps1" ;;
esac
case $(uname -m) in
    x86_64|amd64) arch=amd64 ;;
    arm64|aarch64) arch=arm64 ;;
    armv7*|armv8l) arch=armv7 ;;
    *) fail "Unsupported tarsc architecture: $(uname -m)" ;;
esac
host=$os-$arch
# Read the canonical, indented lock emitted by cmd/package without jq or Python.
# Treat all values as data and reject missing, duplicate or malformed fields.
fields=$(awk -F'"' -v host="$host" '
    $2=="version" {version=$4; v++}
    $2==host {active=1; n++}
    active && /}/ {active=0}
    active && $2=="file" {file=$4; f++}
    active && $2=="sha256" {zip=$4; z++}
    active && $2=="binary_sha256" {bin=$4; b++}
    END {
        if (v!=1 || n!=1 || f!=1 || z!=1 || b!=1 ||
            version !~ /^[0-9]+[.][0-9]+[.][0-9]+(-[a-zA-Z0-9.-]+)?$/ ||
            file != "tarsc-v" version "-" host ".zip" ||
            length(zip)!=64 || length(bin)!=64 || (zip bin) !~ /^[a-f0-9]+$/) exit 1
        print version, file, zip, bin
    }' "$lock") || fail "Missing or invalid $host entry in $lock"
read -r version file zip_sha sha <<END
$fields
END
if command -v sha256sum >/dev/null; then
    digest() { sha256sum < "$1" | awk '{print $1}'; }
elif command -v shasum >/dev/null; then
    digest() { shasum -a 256 < "$1" | awk '{print $1}'; }
else
    fail "Install sha256sum or shasum"
fi
valid() { [ -f "$1" ] && [ -x "$1" ] && [ "$(digest "$1")" = "$sha" ]; }
found() { printf '%s\n' "$1"; exit 0; }
override=${TARSC_EXECUTABLE:-${TARSC_BIN:-}}
if [ -n "$override" ]; then
    case "$override" in /*) ;; *) fail "TARSC_EXECUTABLE/TARSC_BIN must be absolute" ;; esac
    if [ -n "${TARSC_BIN:-}" ] && [ "$TARSC_BIN" != "$override" ] && ! [ "$TARSC_BIN" -ef "$override" ]; then
        fail "Conflicting TARSC_EXECUTABLE and TARSC_BIN"
    fi
    valid "$override" || fail "Missing executable or SHA256 mismatch at $override. Fix or unset TARSC_EXECUTABLE/TARSC_BIN (expected $sha)"
    found "$override"
fi
candidate=$(command -v tarsc || :)
case "$candidate" in /*) if valid "$candidate"; then found "$candidate"; fi ;; esac
cache=${TARSC_CACHE_DIR:-$HOME/.tars/versions}
case "$cache" in /*) ;; *) cache=$PWD/$cache ;; esac
dest=$cache/$version/$host/$sha/tarsc
if valid "$dest"; then found "$dest"; fi
if [ "$resolve" = 1 ]; then
    if [ -n "$candidate" ]; then echo "Skipping incompatible $candidate (expected $sha)" >&2; fi
    printf 'Missing tarsc %s (%s). Install it and retry the build.\n' "$version" "$host" >&2
    printf '  sh "%s/install-tarsc.sh"\n' "$here" >&2
    exit 1
fi
command -v unzip >/dev/null || fail "Install unzip to extract $file"
tmp=$(mktemp -d "${TMPDIR:-/tmp}/tarsc.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
trap 'exit 1' HUP INT TERM
# An unpublished development checkout can use the adjacent verified build.
if [ -z "$assets" ] && [ -z "${TARSC_MIRROR:-}" ]; then
    case "$version" in *-dev*)
        for root in "$here"/../.. "$here"/../../.. "$here"/../../../.. "$here"/../../../../..; do
            if [ -f "$root/protoc/dist/$file" ]; then assets=$root/protoc/dist; break; fi
        done ;;
    esac
fi
if [ -z "$assets" ] && [ -f "$here/../$file" ] && [ -z "${TARSC_MIRROR:-}" ]; then
    assets=$here/..
fi
if [ -n "$assets" ]; then
    cp "$assets/$file" "$tmp/archive.zip"
else
    [ "${TARSC_OFFLINE:-}" != 1 ] || fail "Offline. Use --assets DIRECTORY containing $file"
    case "$version:${TARSC_MIRROR:-}" in *-dev*:) fail "Unpublished build. Use --assets DIRECTORY containing $file or set TARSC_MIRROR" ;; esac
    if [ -n "${TARSC_MIRROR:-}" ]; then
        url="${TARSC_MIRROR%/}/v$version/$file"
    else
        url="https://maven.cnb.cool/tarsyun/tarsc/-/packages/tars/tarsc/$version/tarsc-$version-$host.zip"
    fi
    command -v curl >/dev/null || fail "Install curl or pass --assets DIRECTORY"
    curl -fsSL --retry 2 --max-time 120 --proto '=https,http,file' --proto-redir '=https,http' \
        "$url" -o "$tmp/archive.zip"
fi
[ "$(digest "$tmp/archive.zip")" = "$zip_sha" ] || fail "ZIP SHA256 mismatch: $file"
[ "$(unzip -Z1 "$tmp/archive.zip")" = tarsc ] || fail "Invalid archive contents"
unzip -p "$tmp/archive.zip" tarsc > "$tmp/tarsc"
chmod 700 "$tmp/tarsc"
valid "$tmp/tarsc" || fail "Executable SHA256 mismatch: $file"
"$tmp/tarsc" share --lock "$lock" >/dev/null
valid "$dest" || fail "Cannot install into $cache. Check permissions or set TARSC_CACHE_DIR."
echo "Installed tarsc $version at $dest." >&2
found "$dest"
