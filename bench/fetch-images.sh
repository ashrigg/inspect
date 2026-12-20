#!/usr/bin/env bash
# The published speed set (2026-12-12): copies each image of LIST (images.txt)
# into DIR/NAME as an OCI layout, by digest, its linux/amd64 image.
# Needs skopeo. Usage: fetch-images.sh LIST DIR
set -euo pipefail
list=${1:?usage: fetch-images.sh LIST DIR}
dir=${2:?usage: fetch-images.sh LIST DIR}
mkdir -p "$dir"
grep -v '^#' "$list" | while read -r name ref; do
  [ -n "$name" ] || continue
  [ -e "$dir/$name/index.json" ] && continue
  # The tag is for the reader: skopeo before 1.14 refuses a tag and a
  # digest together, so only the digest is used.
  tagged=${ref%@*}
  skopeo copy -q --override-os linux --override-arch amd64 "docker://${tagged%:*}@${ref#*@}" "oci:$dir/$name:$name"
  echo "$name $(du -sm "$dir/$name" | cut -f1) MB"
done
