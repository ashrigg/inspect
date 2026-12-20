#!/usr/bin/env bash
# The published speed set (2026-12-12): installs the three tools it compares
# Ashrigg Inspect with, at the versions named below, into DIR/bin, each
# checked against the checksums file its project publishes with the
# release. Needs no root. Linux x86_64 only.
#
# Usage: install-tools.sh DIR
# The versions of the 2026-12-12 set; change them here for a later set.
set -euo pipefail
dir=${1:?usage: install-tools.sh DIR}
SYFT=1.57.2
GRYPE=0.122.1
TRIVY=0.77.0
mkdir -p "$dir/bin" "$dir/dl"
cd "$dir/dl"

# get REPO TAG ASSET CHECKSUMS: downloads ASSET and its release's
# checksums file, and stops unless ASSET's line matches.
get() {
  local base=https://github.com/$1/releases/download/$2
  curl -sfLO "$base/$3"
  curl -sfLo "$4" "$base/$4"
  grep " \*\?$3\$" "$4" | sha256sum -c - >&2
}

get anchore/syft "v$SYFT" "syft_${SYFT}_linux_amd64.tar.gz" "syft_${SYFT}_checksums.txt"
get anchore/grype "v$GRYPE" "grype_${GRYPE}_linux_amd64.tar.gz" "grype_${GRYPE}_checksums.txt"
get aquasecurity/trivy "v$TRIVY" "trivy_${TRIVY}_Linux-64bit.tar.gz" "trivy_${TRIVY}_checksums.txt"
tar -xzf "syft_${SYFT}_linux_amd64.tar.gz" -C "$dir/bin" syft
tar -xzf "grype_${GRYPE}_linux_amd64.tar.gz" -C "$dir/bin" grype
tar -xzf "trivy_${TRIVY}_Linux-64bit.tar.gz" -C "$dir/bin" trivy
"$dir/bin/syft" version | awk '/^Version/ {print "syft " $2}'
"$dir/bin/grype" version | awk '/^Version/ {print "grype " $2}'
"$dir/bin/trivy" --version | awk '/^Version/ {print "trivy " $2; exit}'
