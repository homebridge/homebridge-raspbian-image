#!/usr/bin/env bash
# Prints the versions an image is built from, one NAME=value per line.
#
# Usage: package-versions.sh [stream | path to a package.json]     (default: stable)
#
# The versions come from <stream>/package.json, which the dependency bot keeps up to date.
# Every version must be one exact version. A range ("^1.2.3"), "*" or a tag ("latest") stops the
# script, so a build can never take "whatever is newest today".
#
# ffmpeg is the one package with two versions. The 32-bit image runs Node.js 22, and
# ffmpeg-for-homebridge 3.0.0 needs Node.js 24 and has no 32-bit ARM file. So the 32-bit image
# stays on the version in FFMPEG_32BIT below, and the dependency bot only moves the 64-bit one.
# Remove FFMPEG_32BIT when the 32-bit image is retired.
set -euo pipefail

# the last ffmpeg-for-homebridge release with a 32-bit ARM file
FFMPEG_32BIT="2.2.3"

SOURCE="${1:-stable}"

if [ -f "$SOURCE" ]; then
  FILE="$SOURCE"
elif [[ "$SOURCE" =~ ^[a-z]+$ ]]; then
  FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/${SOURCE}/package.json"
else
  echo "package-versions.sh: not a stream name or a file: ${SOURCE}" >&2
  exit 1
fi

exact_version() {
  local name="$1" version
  version="$(jq -r --arg name "$name" '.dependencies[$name] // empty' "$FILE")"
  if ! [[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]]; then
    echo "package-versions.sh: ${name} in ${FILE} must be one exact version, found: '${version}'" >&2
    exit 1
  fi
  printf '%s' "$version"
}

APT_PKG="$(exact_version "@homebridge/homebridge-apt-pkg")"
FFMPEG="$(exact_version "ffmpeg-for-homebridge")"
WIFI_CONNECT="$(exact_version "@homebridge/wifi-connect")"

echo "HOMEBRIDGE_APT_PKG_VERSION=${APT_PKG}"
echo "FFMPEG_FOR_HOMEBRIDGE_VERSION=v${FFMPEG}"
echo "FFMPEG_FOR_HOMEBRIDGE_VERSION_32BIT=v${FFMPEG_32BIT}"
echo "WIFI_CONNECT_VERSION=${WIFI_CONNECT}"
