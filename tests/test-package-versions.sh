#!/usr/bin/env bash
# shellcheck disable=SC2016  # single quotes are meant: that text must reach the script under test as it is
# The build must use exact, written-down versions of everything it installs.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

SCRIPT="$REPO/scripts/package-versions.sh"

out="$("$SCRIPT" stable)"
is "prints the apt package version" grep -qE '^HOMEBRIDGE_APT_PKG_VERSION=[0-9]+\.[0-9]+\.[0-9]+' <<< "$out"
is "prints the ffmpeg version with a leading v" grep -qE '^FFMPEG_FOR_HOMEBRIDGE_VERSION=v[0-9]+\.[0-9]+\.[0-9]+$' <<< "$out"
is "prints the ffmpeg version of the 32-bit image" grep -qE '^FFMPEG_FOR_HOMEBRIDGE_VERSION_32BIT=v2\.[0-9]+\.[0-9]+$' <<< "$out"
is "prints the wifi-connect version" grep -qE '^WIFI_CONNECT_VERSION=[0-9]+\.[0-9]+\.[0-9]+$' <<< "$out"

# ffmpeg-for-homebridge 3 has no 32-bit file: the bot moves the 64-bit image on, never the 32-bit one
jq '.dependencies["ffmpeg-for-homebridge"] = "3.0.0"' "$REPO/stable/package.json" > "$W/package.json"
"$SCRIPT" "$W/package.json" > "$W/ffmpeg3.txt"
has "the 64-bit image follows package.json to ffmpeg 3" "$W/ffmpeg3.txt" "FFMPEG_FOR_HOMEBRIDGE_VERSION=v3.0.0"
has "the 32-bit image stays on ffmpeg 2" "$W/ffmpeg3.txt" "FFMPEG_FOR_HOMEBRIDGE_VERSION_32BIT=v2."
WORKFLOW="$REPO/.github/workflows/create_raspbian_pi-gen.yml"
has "the build workflow gives the 32-bit image its own ffmpeg version" "$WORKFLOW" "--env FFMPEG_FOR_HOMEBRIDGE_VERSION=\${{ matrix.arch == 'arm64' && needs.determine_package_versions.outputs.FFMPEG_FOR_HOMEBRIDGE_VERSION || needs.determine_package_versions.outputs.FFMPEG_FOR_HOMEBRIDGE_VERSION_32BIT }}"
has "the 32-bit checksum is the one of that version" "$WORKFLOW" 'ffmpeg-checksum.sh "$FFMPEG_VERSION_32BIT" arm32v7'

for bad in '^4.2.2' '~4.2.2' '*' 'latest' '4.2' '' '4.2.2 || 5' '>=4'; do
  jq --arg v "$bad" '.dependencies["@homebridge/wifi-connect"] = $v' "$REPO/stable/package.json" > "$W/package.json"
  isnt "stops on the version '$bad'" "$SCRIPT" "$W/package.json"
done

jq 'del(.dependencies["@homebridge/wifi-connect"])' "$REPO/stable/package.json" > "$W/package.json"
isnt "stops when a package is missing" "$SCRIPT" "$W/package.json"
isnt "stops on a name that is not a stream or a file" "$SCRIPT" "../etc"

RUN="$REPO/stage3_homebridge/02-wifi-connect/01-run.sh"
has "the build installs the wifi-connect version it was given" "$RUN" 'npm install -g --ignore-scripts --no-audit --no-fund "@homebridge/wifi-connect@${WIFI_CONNECT_VERSION}" < /dev/null'
has "the build stops when no wifi-connect version was given" "$RUN" ': "${WIFI_CONNECT_VERSION:?'
has "the build workflow hands the wifi-connect version to the build" "$REPO/.github/workflows/create_raspbian_pi-gen.yml" '--env WIFI_CONNECT_VERSION='

tracked="$(jq -r '.directories[] | select(.directory == "stable") | .packages[].name' "$REPO/.github/homebridge-dependency-bot-stable.json" | sort | tr '\n' ' ')"
used="$(jq -r '.dependencies | keys[]' "$REPO/stable/package.json" | sort | tr '\n' ' ')"
same "the dependency bot tracks every package in stable/package.json" "$tracked" "$used"

finish
