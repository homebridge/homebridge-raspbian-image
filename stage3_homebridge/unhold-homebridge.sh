#!/bin/bash -e

# Takes the hold off the Homebridge package, so it gets updates on the Pi.
# EXPORT_IMAGE adds this to pi-gen's steps, right after pi-gen's own package update.
# scripts/check-image.sh fails the build when the package is still on hold in the finished image.
on_chroot << EOF
apt-mark unhold homebridge
EOF
