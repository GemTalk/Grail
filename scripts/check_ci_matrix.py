#!/usr/bin/env python3
"""Check that ci.yml's test-main jobs run every shard and every follow-up check.

Each job names the shards it runs (GRAIL_TEST_SHARDS, out of GRAIL_TEST_WORKERS)
and its part of the checks after them (GRAIL_FOLLOWUP_PART).  No job sees what
the others run, so a shard or a part missing from the matrix would leave its
tests out of a green run.

    scripts/check_ci_matrix.py [WORKFLOW]
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def problems(text):
    out = []
    workers = re.findall(r"\bGRAIL_TEST_WORKERS=(\d+)", text)
    names = re.findall(r"^ *name: \[([^\]]*)\]", text, re.M)
    legs = re.findall(r'- \{ name: (\w+), shards: "([\d ]*)", part: "(\d+)/(\d+)" \}', text)
    if len(workers) != 1 or len(names) != 1 or not legs:
        return [f"cannot read the matrix: {len(workers)} GRAIL_TEST_WORKERS, {len(names)} name list(s), {len(legs)} leg(s)"]
    listed = [n.strip() for n in names[0].split(",")]
    if sorted(listed) != sorted(leg[0] for leg in legs):
        out.append(f"the name list {listed} and the include entries {[leg[0] for leg in legs]} differ")
    shards = sorted(int(s) for leg in legs for s in leg[1].split())
    if shards != list(range(int(workers[0]))):
        out.append(f"the jobs run shards {shards}, not each of 0 to {int(workers[0]) - 1} once")
    parts = sorted((int(k), int(n)) for _, _, k, n in legs)
    if parts != [(k, len(legs)) for k in range(len(legs))]:
        out.append(f"the jobs run parts {['%d/%d' % p for p in parts]}, not each of {len(legs)} once")
    return out


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, ".github/workflows/ci.yml")
    with open(path, encoding="utf-8") as f:
        found = problems(f.read())
    for p in found:
        print(f"{path}: {p}", file=sys.stderr)
    if not found:
        print("the CI matrix runs every shard and every follow-up part once")
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main())
