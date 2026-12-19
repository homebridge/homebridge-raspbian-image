#!/usr/bin/env bash
# shellcheck disable=SC2016  # single quotes are meant: that text must reach the other shell as it is
# pi-gen updates every package while it makes the image. Homebridge must keep the version the
# image is built for, and must get updates again on the Pi.
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"

# the part of pi-gen that makes the image, with its own update step
PIGEN="$W/export-image"
mkdir -p "$PIGEN/02-set-sources"
printf '#!/bin/bash -e\non_chroot <<< "apt-get -y dist-upgrade"\n' > "$PIGEN/02-set-sources/01-run.sh"
chmod 755 "$PIGEN/02-set-sources/01-run.sh"

# read_export_image: reads EXPORT_IMAGE the way pi-gen's build.sh does (which runs with "bash -e")
read_export_image() {
  EXPORT_DIR="$REPO/stage3_homebridge" STAGE_DIR="$PIGEN" \
    bash -e -c 'source "$EXPORT_DIR/EXPORT_IMAGE"; printf "suffix=[%s]\n" "$IMG_SUFFIX"'
}
same "pi-gen can read EXPORT_IMAGE, and the image name gets no suffix" "$(read_export_image 2>&1)" "suffix=[]"

# pi-gen runs 00-run.sh to 99-run.sh of a folder in order, and only those that are programs
fake apt-get
fake apt-mark
(
  # shellcheck disable=SC2317  # called by the scripts under test
  on_chroot() { bash -e "$@"; }
  export -f on_chroot
  cd "$PIGEN/02-set-sources" || exit 1
  for script in [0-9][0-9]-run.sh; do
    [ -x "$script" ] || continue
    PATH="$W/bin:$PATH" "./$script" || exit 1
  done
) > "$W/export.log" 2>&1
same "the steps that make the image run" "$?" "0"
same "the hold is taken off right after pi-gen's update, not before it" "$(calls | tr '\n' ';')" \
  "apt-get -y dist-upgrade;apt-mark unhold homebridge;"

# if pi-gen ever moves its update step, the build must stop, and not ship an image on hold
rm -rf "${PIGEN:?}/02-set-sources"
isnt "the build stops when pi-gen's update step is not where it is expected" read_export_image

finish
