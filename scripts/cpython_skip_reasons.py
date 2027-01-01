#!/usr/bin/env python3
"""Why the CPython suite skipped what it skipped.

    scripts/cpython_skip_reasons.py                    # every module last run
    scripts/cpython_skip_reasons.py test.test_socket   # one or more of them
    scripts/cpython_skip_reasons.py --dir <folder>     # .out files from CI

scripts/run_cpython_suite.sh leaves one .out file per module in out/cpython,
with a GRAIL_SKIP line for each skip its GRAIL_RESULT line counts.  This
prints the reasons, commonest first, with the modules each came from.
[grail] marks a skip asked for by scripts/cpython_suite_skips.txt.

out/cpython keeps the file of every module ever run there, so the total can
mix runs: name the modules, or give the folder of one run, to be sure.
"""

import argparse
import collections
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def read(path):
    """(skipped count from the result line or None, [reason, ...])"""
    count, reasons = None, []
    with open(path, encoding='utf-8', errors='replace') as f:
        for line in f:
            if line.startswith('GRAIL_SKIP|'):
                reasons.append(line.rstrip('\n').split('|', 1)[1].strip())
            elif line.startswith('GRAIL_RESULT|'):
                found = re.search(r'\|skipped=(\d+)', line)
                count = int(found.group(1)) if found else None
                if '|status=SKIP|tests=0|' in line:
                    # skipped at import: the reason is the result's detail
                    count = 1
                    reasons.append(line.rstrip('\n').partition('|detail=')[2])
    return count, reasons


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument('modules', nargs='*', help='dotted names, e.g. test.test_socket')
    ap.add_argument('--dir', default=os.path.join(ROOT, 'out', 'cpython'))
    args = ap.parse_args()
    names = args.modules or sorted(
        f[:-4] for f in os.listdir(args.dir) if f.endswith('.out'))
    by_reason = collections.defaultdict(collections.Counter)
    unexplained, missing = [], []
    for name in names:
        path = os.path.join(args.dir, name + '.out')
        if not os.path.exists(path):
            missing.append(name)
            continue
        count, reasons = read(path)
        for reason in reasons:
            by_reason[reason or '(no reason given)'][name] += 1
        if count is not None and count != len(reasons):
            unexplained.append('%s: %d skipped, %d reasons' % (name, count, len(reasons)))
    total = sum(sum(c.values()) for c in by_reason.values())
    print('%d skips, %d reasons, %d modules' % (total, len(by_reason), len(names) - len(missing)))
    for reason, where in sorted(by_reason.items(), key=lambda kv: (-sum(kv[1].values()), kv[0])):
        print('%6d  %s' % (sum(where.values()), reason))
        print('        ' + ', '.join('%s %d' % kv for kv in where.most_common(6))
              + (', ...' if len(where) > 6 else ''))
    for line in unexplained:
        print('counts differ (run before the reasons were recorded?): ' + line)
    for name in missing:
        print('no result file: ' + name)
    return 1 if missing or unexplained else 0


if __name__ == '__main__':
    sys.exit(main())
