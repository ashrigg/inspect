# Ashrigg Inspect's speed set

The scripts that measured Ashrigg Inspect against Syft, Grype and Trivy
on 2026-12-12, with that set's raw results in `2026-12-12/`. The tables,
the machine and the method are published with the results; these files
let anyone run the same set on their own machine.

| File | What it does |
| :--- | :--- |
| `install-tools.sh DIR` | Installs Syft, Grype and Trivy at the set's versions into `DIR/bin`, each checked against its release's checksums file. Linux x86_64, no root. |
| `images.txt` | The ten images, each pinned by the digest of its multi-platform index. |
| `fetch-images.sh images.txt DIR` | Copies each image's linux/amd64 image into `DIR/NAME` as an OCI layout, by digest (needs `skopeo`). |
| `run.sh ASHRIGG_INSPECT TOOLS_BIN IMAGES_DIR SAMPLES OUT` | Runs the set: each image's SBOM and audit, cold and warm, the tools taking turns sample by sample. One line per run in `OUT/runs.txt`, the versions in `OUT/versions.txt`. |
| `summary.py OUT/runs.txt images.txt` | The tables: medians with their range, peak memory, data received and cache size. |

## Run it

On a Linux x86_64 machine with nothing else running, `skopeo`,
`/usr/bin/time` and Python 3, and the Ashrigg Inspect release archive
for x86_64 Linux unpacked in `inspect/`:

```sh
./install-tools.sh tools
./fetch-images.sh images.txt images
./run.sh inspect/ashrigg-inspect tools/bin images 5 out
python3 summary.py out/runs.txt images.txt
```

Five samples took 1 hour 39 minutes on 8 vCPUs (2026-12-12); the cold audits are most
of it, because each downloads its tool's vulnerability data afresh.
Your numbers will differ: the network, the CPU and the age of each
tool's data all change them.
