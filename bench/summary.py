#!/usr/bin/env python3
"""The published speed set (2026-12-12): tables from run.sh's runs.txt.

Usage: summary.py RUNS_TXT [IMAGES_TXT]

For each image, task (sbom, audit) and phase (cold, warm), one Markdown
row: each tool's median wall seconds with its minimum and maximum, the
number of runs, and its median peak memory; Ashrigg Inspect's ratio to
the fastest other tool; and "Inspect slower" where its median is above
another tool's. A cell whose runs disagree on the count (packages or
findings) or that had an exit status above 1 is marked with "!" and
listed below the tables.
"""
import statistics
import sys

TOOLS = {"sbom": ["inspect", "syft", "trivy"], "audit": ["inspect", "grype", "trivy"]}
NAMES = {"inspect": "Inspect", "syft": "Syft", "grype": "Grype", "trivy": "Trivy"}


def main():
    rows = {}
    order = []
    for line in open(sys.argv[1]):
        f = line.split()
        if len(f) != 13:
            continue
        sample, image, task, tool, phase = f[:5]
        seconds, user, system, peak, rx, cache = map(float, f[5:11])
        count, status = f[11], int(f[12])
        if image not in order:
            order.append(image)
        rows.setdefault((image, task, phase, tool), []).append(
            dict(s=seconds, peak=peak, rx=rx, cache=cache, count=count, status=status))
    if len(sys.argv) > 2:
        listed = [l.split()[0] for l in open(sys.argv[2]) if l.strip() and not l.startswith("#")]
        order = [n for n in listed if n in order] + [n for n in order if n not in listed]
    notes = []
    for task in ("sbom", "audit"):
        tools = TOOLS[task]
        print(f"\n### {task}\n")
        head = ["Image", "Phase"] + [f"{NAMES[t]} s (min–max)" for t in tools]
        head += ["n", "Peak MB " + " / ".join(NAMES[t] for t in tools), "Inspect ÷ fastest other", ""]
        print("| " + " | ".join(head) + " |")
        print("| :--- | :--- | " + " | ".join(["---:"] * (len(head) - 3)) + " | :--- |")
        for image in order:
            for phase in ("cold", "warm"):
                cells, medians, peaks, ns = [], {}, [], set()
                for t in tools:
                    v = rows.get((image, task, phase, t))
                    if not v:
                        cells.append("–")
                        peaks.append("–")
                        continue
                    times = [r["s"] for r in v]
                    medians[t] = statistics.median(times)
                    ns.add(len(v))
                    mark = ""
                    if len({r["count"] for r in v}) > 1 or any(r["status"] > 1 for r in v):
                        mark = "!"
                        notes.append(f"{image} {task} {phase} {t}: counts "
                                     f"{[r['count'] for r in v]}, exits {[r['status'] for r in v]}")
                    cells.append(f"{medians[t]:.2f} ({min(times):.2f}–{max(times):.2f}){mark}")
                    peaks.append(f"{statistics.median(r['peak'] for r in v):.0f}")
                others = [medians[t] for t in tools[1:] if t in medians]
                ratio, label = "–", ""
                if "inspect" in medians and others:
                    best = min(others)
                    ratio = f"{medians['inspect'] / best:.2f}" if best > 0 else "–"
                    slower = [NAMES[t] for t in tools[1:] if t in medians and medians["inspect"] > medians[t]]
                    if slower:
                        label = "**Inspect slower** than " + " and ".join(slower)
                n = "/".join(str(x) for x in sorted(ns)) or "0"
                print(f"| `{image}` | {phase} | " + " | ".join(cells) + f" | {n} | "
                      + " / ".join(peaks) + f" | {ratio} | {label} |")
    print("\n### Data received and cache size (audit, cold, medians)\n")
    print("| Image | " + " | ".join(f"{NAMES[t]} MB received / cache" for t in TOOLS["audit"]) + " | Findings " +
          " / ".join(NAMES[t] for t in TOOLS["audit"]) + " |")
    print("| :--- | " + " | ".join(["---:"] * 4) + " |")
    for image in order:
        cells, counts = [], []
        for t in TOOLS["audit"]:
            v = rows.get((image, "audit", "cold", t))
            if not v:
                cells.append("–")
                counts.append("–")
                continue
            cells.append(f"{statistics.median(r['rx'] for r in v):.0f} / "
                         f"{statistics.median(r['cache'] for r in v):.0f}")
            counts.append("/".join(sorted({r["count"] for r in v})))
        print(f"| `{image}` | " + " | ".join(cells) + " | " + " / ".join(counts) + " |")
    if notes:
        print("\nCells marked !:\n")
        for n in notes:
            print(f"- {n}")


if __name__ == "__main__":
    main()
