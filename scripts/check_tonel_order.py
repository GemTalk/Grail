#!/usr/bin/env python3
"""Check that every Tonel file's methods are in Rowan's canonical order, and put them in it.

    scripts/check_tonel_order.py                  # every .st file under src
    scripts/check_tonel_order.py PATH ...         # these files, or the .st files under these dirs
    scripts/check_tonel_order.py --fix PATH ...   # re-sort the methods of the files out of order
    scripts/check_tonel_order.py --rev REV PATH   # the files as they are in commit REV, PATH
                                                  # from the top of the current repository

Rowan's strict Tonel reader refuses a file whose methods are out of order ("The method ... is not
in canonical order"), and it does so at install, so every SUnit shard fails before it runs a test.
Two branches that each add a method at the same place are both in order on their own, and git
merges them without a conflict -- in whichever order it likes.  That is how a merge group holding
#2953 and #2989 failed every shard on 2026-12-22, and every PR queued behind it failed with it.

The order is tonel_methods.order_key: class side first, then by selector in Unicode collation
order.  It agrees with every method of every file in src, which Rowan loads.  A method that occurs
twice in one file is reported too; --fix leaves that to a person, since one copy has to go.

Exits 1 when a file is out of order or has a duplicate, 0 otherwise.  --fix exits 0 once it has
sorted every file it could, and 1 when a duplicate is left.
"""
import argparse
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from tonel_methods import join_blocks, order_key, split_blocks  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def problems(text):
    """(misplaced, duplicates) of a Tonel file's text: each misplaced entry is (method, the method
    before it, which it belongs before); each duplicate is (meta, selector)."""
    header, blocks = split_blocks(text)
    misplaced = []
    for before, after in zip(blocks, blocks[1:]):
        if order_key(before[0], before[1]) > order_key(after[0], after[1]):
            misplaced.append(((after[0], after[1]), (before[0], before[1])))
    seen, duplicates = set(), []
    for meta, sel, _ in blocks:
        if (meta, sel) in seen and (meta, sel) not in duplicates:
            duplicates.append((meta, sel))
        seen.add((meta, sel))
    return misplaced, duplicates


def sorted_text(text):
    header, blocks = split_blocks(text)
    return join_blocks(header, sorted(blocks, key=lambda b: order_key(b[0], b[1])))


def class_name(text):
    for line in text.splitlines():
        if line.startswith('\t#name : '):
            return line.split(':', 1)[1].strip().rstrip(',').strip("'")
    return '?'


def shown(name, meta_sel):
    meta, sel = meta_sel
    return '%s%s >> %s' % (name, ' class' if meta else '', sel)


def working_tree_files(paths):
    for path in paths:
        if os.path.isdir(path):
            for d, _, names in os.walk(path):
                for n in sorted(names):
                    if n.endswith('.st'):
                        yield os.path.join(d, n)
        elif path.endswith('.st'):
            yield path


def files_at(rev, paths):
    """{path: text} of the .st files under paths (from the top of the current directory's
    repository) in commit rev, read with one git process."""
    top = subprocess.run(['git', 'rev-parse', '--show-toplevel'],
                         check=True, capture_output=True, text=True).stdout.strip()
    names = subprocess.run(['git', '-C', top, 'ls-tree', '-r', '--name-only', rev, '--'] + paths,
                           check=True, capture_output=True, text=True).stdout.split('\n')
    names = [n for n in names if n.endswith('.st')]
    query = ''.join('%s:%s\n' % (rev, n) for n in names).encode('utf-8')
    out = subprocess.run(['git', '-C', top, 'cat-file', '--batch'], input=query,
                         check=True, capture_output=True).stdout
    texts, at = {}, 0
    for n in names:
        eol = out.index(b'\n', at)
        size = int(out[at:eol].split()[2])
        texts[n] = out[eol + 1:eol + 1 + size].decode('utf-8')
        at = eol + 1 + size + 1
    return texts


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    ap.add_argument('paths', nargs='*', help='files or directories (default: src)')
    ap.add_argument('--fix', action='store_true', help='re-sort the methods of each file out of order')
    ap.add_argument('--rev', help='check the files as they are in this commit')
    args = ap.parse_args()
    if args.fix and args.rev:
        ap.error('--fix works on the working tree, not on --rev')
    if args.rev:
        texts = files_at(args.rev, args.paths or ['src'])
    else:
        texts = {}
        for p in working_tree_files(args.paths or [os.path.join(ROOT, 'src')]):
            with open(p, encoding='utf-8') as f:
                texts[p] = f.read()

    bad, fixed, left = [], [], []
    for path in sorted(texts):
        text = texts[path]
        misplaced, duplicates = problems(text)
        if not misplaced and not duplicates:
            continue
        rel = os.path.relpath(path, ROOT) if os.path.isabs(path) else path
        name = class_name(text)
        if args.fix and misplaced:
            with open(path, 'w', encoding='utf-8') as f:
                f.write(sorted_text(text))
            fixed.append(rel)
            misplaced = []
        for method, before in misplaced:
            print('%s: %s is out of order: it belongs before %s' % (rel, shown(name, method), shown(name, before)))
        for dup in duplicates:
            print('%s: %s occurs more than once' % (rel, shown(name, dup)))
        if misplaced:
            bad.append(rel)
        if duplicates:
            left.append(rel)
    for rel in fixed:
        print('sorted the methods of %s' % rel)
    if bad:
        print('%d Tonel file(s) out of Rowan\'s canonical order, which Rowan refuses at install.' % len(bad))
        print('scripts/check_tonel_order.py --fix %s puts them in order.' % ' '.join(bad))
    if left:
        print('%d Tonel file(s) define a method twice; remove one copy by hand.' % len(left))
    if not bad and not left:
        print('Tonel method order: %d file(s) in canonical order' % len(texts))
    return 1 if bad or left else 0


if __name__ == '__main__':
    sys.exit(main())
