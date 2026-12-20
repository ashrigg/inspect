#!/usr/bin/env bash
# The published speed set (2026-12-12): Ashrigg Inspect against Syft, Grype and
# Trivy, on the images of images.txt (OCI layouts from fetch-images.sh).
#
# Two tasks per image, each with three tools:
#   sbom   ashrigg-inspect sbom (SPDX), syft (SPDX), trivy (SPDX)
#   audit  ashrigg-inspect audit, grype, trivy (vulnerabilities only)
# and two phases per tool:
#   cold   an empty cache folder of the tool's own (a CI job's first run,
#          or one without a cache): the vulnerability data is downloaded
#          and, for Trivy, the layers analyzed afresh;
#   warm   the same command again on the cache the cold run left (a job
#          that restored its cache). Each tool runs as it does by default:
#          Grype asks whether a newer database exists, Trivy reads its
#          database's metadata, Ashrigg Inspect's copies are younger than
#          a day, so none of them downloads its data again.
# Only the tools' own update notices are switched off (Syft's and Grype's
# GRYPE/SYFT_CHECK_FOR_APP_UPDATE, Trivy's --skip-version-check): they
# ask about a newer release of the tool, not of its data, and Ashrigg
# Inspect makes no such request.
#
# The tools take turns sample by sample: sample N runs every image, and
# within each image and task the three tools in an order that rotates
# by one each sample, each tool's cold run followed by its warm run.
#
# Usage: run.sh ASHRIGG_INSPECT TOOLS_BIN IMAGES_DIR SAMPLES OUT [NAME...]
# NAME defaults to every layout in IMAGES_DIR. Writes one line per run to
# OUT/runs.txt:
#   sample image task tool phase seconds user_s sys_s peak_MB rx_MB cache_MB count exit
# (count: SPDX packages for sbom, findings or matches for audit; rx_MB:
# what the network interface received during the run). Run nothing else
# on the machine meanwhile. summary.py makes the tables.
set -uo pipefail
usage="usage: run.sh ASHRIGG_INSPECT TOOLS_BIN IMAGES_DIR SAMPLES OUT [NAME...]"
inspect=${1:?$usage}
tools=${2:?$usage}
images=${3:?$usage}
samples=${4:?$usage}
out=${5:?$usage}
shift 5
names=("$@")
if [ ${#names[@]} -eq 0 ]; then
  for d in "$images"/*/; do names+=("$(basename "$d")"); done
fi
export PATH=$tools:$PATH GRYPE_CHECK_FOR_APP_UPDATE=false SYFT_CHECK_FOR_APP_UPDATE=false
mkdir -p "$out/caches"
results=$out/runs.txt
touch "$results"
nic=$(ip route show default | awk '{print $5; exit}')
rx() { cat "/sys/class/net/$nic/statistics/rx_bytes"; }
{
  echo "date $(date -u +%FT%TZ)"
  echo "host $(nproc) CPUs, $(free -g | awk '/^Mem/ {print $2}') GB, $(. /etc/os-release; echo "$PRETTY_NAME"), kernel $(uname -r)"
  "$inspect" --version
  echo "sha256 $(sha256sum "$inspect" | cut -c1-64)"
  syft version | awk '/^Version/ {print "syft " $2}'
  grype version | awk '/^Version/ {print "grype " $2}'
  trivy --version | awk '/^Version/ {print "trivy " $2; exit}'
} > "$out/versions.txt"
cat "$out/versions.txt"

# count KIND FILE: the packages or findings in a tool's output.
count() {
  python3 -I - "$1" "$2" <<'PYEOF'
import json, sys
kind, path = sys.argv[1], sys.argv[2]
try:
    d = json.load(open(path))
except Exception:
    print("-")
    sys.exit()
if kind == "sbom":
    print(len(d.get("packages") or []))
elif kind == "inspect":
    print(len(d["findings"]))
elif kind == "grype":
    print(len(d["matches"]))
elif kind == "trivy":
    print(sum(len(r.get("Vulnerabilities") or []) for r in d.get("Results") or []))
PYEOF
}

# one SAMPLE IMAGE TASK TOOL PHASE CACHE: times one run and records it.
one() {
  local sample=$1 image=$2 task=$3 tool=$4 phase=$5 cache=$6
  local layout=$images/$image cmd before after status seconds user sys kb kind
  case $task.$tool in
    sbom.inspect) cmd=(env "ASHRIGG_INSPECT_CACHE=$cache" "$inspect" sbom --format spdx "oci:$layout") ;;
    sbom.syft) cmd=(syft -q -o spdx-json "oci-dir:$layout") ;;
    sbom.trivy) cmd=(trivy image --input "$layout" -q --skip-version-check --cache-dir "$cache" --format spdx-json) ;;
    audit.inspect) cmd=(env "ASHRIGG_INSPECT_CACHE=$cache" "$inspect" audit --format json "oci:$layout") ;;
    audit.grype) cmd=(env "GRYPE_DB_CACHE_DIR=$cache" grype -q -o json "oci-dir:$layout") ;;
    audit.trivy) cmd=(trivy image --input "$layout" -q --skip-version-check --cache-dir "$cache" --scanners vuln -f json) ;;
  esac
  before=$(rx)
  /usr/bin/time -f '%e %U %S %M' -o "$out/time" "${cmd[@]}" > "$out/out.json" 2> "$out/err"
  status=$?
  after=$(rx)
  # An audit that finds something may exit 1: its output still counts.
  if [ $status -gt 1 ]; then
    echo "$sample $image $task $tool $phase: exit $status" >&2
    tail -3 "$out/err" >&2
  fi
  read -r seconds user sys kb < <(tail -1 "$out/time")
  case $task.$tool in sbom.*) kind=sbom ;; *) kind=$tool ;; esac
  line="$sample $image $task $tool $phase $seconds $user $sys $((kb / 1024)) $(((after - before) / 1048576)) $(($(du -sb "$cache" | cut -f1) / 1048576)) $(count "$kind" "$out/out.json") $status"
  echo "$line"
  echo "$line" >> "$results"
}

for sample in $(seq 1 "$samples"); do
  for image in "${names[@]}"; do
    [ -e "$images/$image/index.json" ] || { echo "no layout $images/$image" >&2; exit 1; }
    for task in sbom audit; do
      if [ $task = sbom ]; then order=(inspect syft trivy); else order=(inspect grype trivy); fi
      shift_by=$(((sample - 1) % 3))
      order=("${order[@]:$shift_by}" "${order[@]:0:$shift_by}")
      for tool in "${order[@]}"; do
        cache=$out/caches/$tool
        rm -rf "$cache"
        mkdir -p "$cache"
        one "$sample" "$image" "$task" "$tool" cold "$cache"
        one "$sample" "$image" "$task" "$tool" warm "$cache"
        rm -rf "$cache"
      done
    done
  done
done
rm -f "$out/out.json" "$out/err" "$out/time"
echo "done $(date -u +%FT%TZ)" >> "$out/versions.txt"
