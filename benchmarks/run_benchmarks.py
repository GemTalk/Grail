#!/usr/bin/env python3
"""Run the same Python benchmarks under CPython and Grail, and compare them.

Run it from the repository root, under CPython 3.11 or later:

    python3.14 benchmarks/run_benchmarks.py                 # everything
    python3.14 benchmarks/run_benchmarks.py --fast          # smoke test
    python3.14 benchmarks/run_benchmarks.py -b nbody -b 'regex_.*'
    python3.14 benchmarks/run_benchmarks.py --arms cpython,grail,grail-text

Each benchmark file runs once per ARM, in a fresh process, and prints
BENCH_RESULT lines (see benchmarks/pyperformance/pyperf.py).  The arms are

    cpython     --python (default: python3.14)
    grail       ./grail, codegen as installed (the IR path by default)
    grail-text  ./grail with GRAIL_IR_CODEGEN=0 (the text codegen path)

and they alternate per benchmark, so a drift in machine load lands on all of
them rather than on whichever ran last.  The report -- per-benchmark times,
the Grail/CPython ratio, and a geometric mean per group -- is printed and
written to out/bench/<host>-<date>.md, with the raw numbers beside it as
.json.  benchmarks/README.md says what the numbers mean and what they don't.
"""

import argparse
import ast
import datetime
import json
import math
import os
import platform
import re
import signal
import socket
import statistics
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SUITE = os.path.join(HERE, 'pyperformance')
MICRO = os.path.join(HERE, 'micro')

# Files that need arguments, and the runs to make of them: (label, args).
# Only pickle's pure-Python variants: the accelerated ones measure CPython's
# _pickle C module against Grail's Python one, which is not one comparison.
VARIANTS = {
    'bm_pickle.py': [('pickle_pure_python', ['--pure-python', 'pickle']),
                     ('unpickle_pure_python', ['--pure-python', 'unpickle'])],
}

# Benchmarks whose time, under CPython, goes mostly into C: the regex engine,
# json's scanner and encoder, binascii (base64 and base16, but not base32 or
# the 85s, which base64.py writes in Python), _decimal, long-integer
# arithmetic.  They compare implementations of a library, not of the
# language, and are kept out of the "interpreter" geometric mean so neither
# group hides the other.
LIBRARY = re.compile(r'^(json_|regex_|base64_|urlsafe_base64_|base16_|decimal_|pidigits)')

ARMS = {
    'cpython': 'CPython',
    'grail': 'Grail',
    'grail-text': 'Grail (text codegen)',
}


def discover():
    """Answer [(label, path, extra_args)] for every benchmark run."""
    runs = []
    for directory in (SUITE, MICRO):
        for fn in sorted(os.listdir(directory)):
            if not (fn.startswith('bm_') and fn.endswith('.py')):
                continue
            path = os.path.join(directory, fn)
            for label, args in VARIANTS.get(fn, [(fn[3:-3], [])]):
                runs.append((label, path, args))
    return runs


def arm_command(arm, opts, path, args):
    env = dict(os.environ)
    if arm == 'cpython':
        cmd = [opts.python, path]
    else:
        cmd = [opts.grail, path]
        if arm == 'grail-text':
            env['GRAIL_IR_CODEGEN'] = '0'
        else:
            env.pop('GRAIL_IR_CODEGEN', None)
    return cmd + args + opts.bench_args, env


def cwd_for(arm, opts):
    """./grail reads .setenv and .topazini from its working directory."""
    return ROOT if arm == 'cpython' else opts.grail_root


def run_one(arm, opts, label, path, args):
    """Run one benchmark file under one arm: answer a list of result dicts,
    or a single {'error': ...} entry."""
    cmd, env = arm_command(arm, opts, path, args)
    t0 = time.perf_counter()
    # Its own process group, so a timeout reaches the gem: ./grail is a shell
    # script, and killing it alone would leave topaz running, and timing the
    # next benchmark alongside.
    proc = subprocess.Popen(cmd, env=env, cwd=cwd_for(arm, opts),
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                            text=True, errors='replace', start_new_session=True)
    try:
        stdout, stderr = proc.communicate(timeout=opts.timeout)
    except subprocess.TimeoutExpired:
        os.killpg(proc.pid, signal.SIGKILL)
        proc.communicate()
        return [{'error': 'TIMEOUT after %ds' % opts.timeout}]
    proc.stdout, proc.stderr = stdout, stderr
    wall = time.perf_counter() - t0
    results = []
    for line in proc.stdout.splitlines():
        if line.startswith('BENCH_RESULT '):
            try:
                r = ast.literal_eval(line[len('BENCH_RESULT '):])
            except (ValueError, SyntaxError) as e:
                return [{'error': 'unparsable result line: %s' % e}]
            r['wall'] = wall
            results.append(r)
    if proc.returncode != 0 or not results:
        return [{'error': first_error(proc), 'partial': results}]
    return results


def first_error(proc):
    """The line that names the failure: the last 'SomeError: ...' line of the
    output, else its last non-blank line."""
    lines = [l.strip() for l in (proc.stderr + '\n' + proc.stdout).splitlines()
             if l.strip()]
    for l in reversed(lines):
        if re.match(r'^[A-Za-z_.]*(Error|Exception|Exit)\b', l) or l.startswith('ERROR'):
            return l[:200]
    return (lines[-1][:200] if lines else 'exit %d, no output' % proc.returncode)


def startup(arm, opts, n=10):
    """Median wall time of a process that does nothing."""
    if arm == 'cpython':
        cmd = [opts.python, '-c', 'pass']
    else:
        cmd = [opts.grail, '-c', 'pass']
    env = dict(os.environ)
    if arm == 'grail-text':
        env['GRAIL_IR_CODEGEN'] = '0'
    times = []
    for _ in range(n + 1):
        t0 = time.perf_counter()
        subprocess.run(cmd, env=env, cwd=cwd_for(arm, opts), capture_output=True)
        times.append(time.perf_counter() - t0)
    return statistics.median(times[1:])      # the first warms the file cache


def capture(cmd, cwd=ROOT, **kw):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, cwd=cwd,
                              timeout=60, **kw).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return ''


def environment(opts, arms):
    env = {
        'host': socket.gethostname().split('.')[0],
        'date': datetime.datetime.now().strftime('%Y-%m-%d %H:%M'),
        'platform': platform.platform(),
        'machine': platform.machine(),
        'cpus': os.cpu_count(),
        'loadavg_start': os.getloadavg()[0],
        'commit': capture(['git', 'rev-parse', '--short', 'HEAD'], cwd=HERE),
        'dirty': bool(capture(['git', 'status', '--porcelain', '--untracked-files=no', '.'], cwd=HERE)),
        'cpython': capture([opts.python, '-c', 'import sys; print(sys.version.split()[0])']),
        'bench_args': ' '.join(opts.bench_args),
    }
    if sys.platform == 'darwin':
        env['cpu'] = capture(['sysctl', '-n', 'machdep.cpu.brand_string'])
    else:
        model = [l.split(':', 1)[1].strip() for l in
                 capture(['lscpu']).splitlines() if l.startswith('Model name')]
        env['cpu'] = model[0] if model else ''
    if any(a.startswith('grail') for a in arms):
        g = opts.grail_root
        env['grail'] = capture([opts.grail, '-c', 'import sys; print(sys.version)'], cwd=g)
        env['grail_commit'] = capture(['git', 'rev-parse', '--short', 'HEAD'], cwd=g)
        env['native_code'] = capture(
            ['./scripts/evaluate.sh',
             'System gemConfigurationAt: #GemNativeCodeEnabled'], cwd=g)
    return env


# ---------------------------------------------------------------- reporting

def fmt_time(t):
    if t is None:
        return ''
    for unit, scale in (('s', 1), ('ms', 1e-3), ('us', 1e-6), ('ns', 1e-9)):
        if t >= scale:
            return '%.3g %s' % (t / scale, unit)
    return '%.3g ns' % (t / 1e-9)


def median_of(r):
    return statistics.median(r['samples'])


def spread(r):
    s = r['samples']
    m = statistics.median(s)
    return (max(s) - min(s)) / m * 100 if m else 0


def geomean(xs):
    xs = [x for x in xs if x and x > 0]
    return math.exp(sum(math.log(x) for x in xs) / len(xs)) if xs else None


def group_of(name):
    if name.startswith('op_'):
        return 'micro'
    return 'library' if LIBRARY.match(name) else 'interpreter'


def report(env, arms, table, starts):
    """table: {name: {arm: result-or-error}}"""
    grails = [a for a in arms if a != 'cpython']
    out = []
    w = out.append
    w('# Grail vs CPython: %s, %s' % (env['host'], env['date']))
    w('')
    w('| | |')
    w('| --- | --- |')
    w('| machine | %s, %s CPUs (%s) |' % (env['cpu'] or env['machine'], env['cpus'], env['platform']))
    if env['commit']:
        w('| benchmarks commit | `%s`%s |' % (env['commit'], ' (uncommitted changes)' if env['dirty'] else ''))
    else:
        w('| benchmarks commit | (a copy outside git) |')
    w('| CPython | %s |' % env['cpython'])
    if 'grail' in env:
        w('| Grail | %s, commit `%s` |' % (env['grail'], env['grail_commit']))
        w('| GemNativeCodeEnabled | %s |' % (env['native_code'] or '?'))
    w('| load average | %.2f at start, %.2f at end |' % (env['loadavg_start'], env['loadavg_end']))
    if env['bench_args']:
        w('| benchmark options | `%s` |' % env['bench_args'])
    w('')
    w('Times are the median per iteration. **x** is the Grail time divided by the')
    w('CPython time: 1.0 is parity, higher is slower. *first x* is the same ratio')
    w('for the first call alone, before anything is warm. *spread* is')
    w('(max-min)/median over the samples; 0% means one sample (see benchmarks/README.md).')
    w('')

    if starts:
        w('## Startup (`-c pass`, median of 10)')
        w('')
        w('| ' + ' | '.join(ARMS[a] for a in arms) + ' |')
        w('|' + ' --- |' * len(arms))
        w('| ' + ' | '.join(fmt_time(starts[a]) for a in arms) + ' |')
        w('')

    ratios = {(g, a): [] for g in ('interpreter', 'library', 'micro') for a in grails}
    failures = []
    for group in ('interpreter', 'library', 'micro'):
        names = [n for n in table if group_of(n) == group]
        if not names:
            continue
        w('## %s' % {'interpreter': 'Interpreter-bound benchmarks (pyperformance)',
                     'library': 'Library-bound benchmarks (pyperformance; C under CPython)',
                     'micro': 'Single operations (benchmarks/micro)'}[group])
        w('')
        firsts = group != 'micro'     # one pass of ten ops is timer noise
        head = ['benchmark']
        for a in arms:
            head.append(ARMS[a])
            if a != 'cpython':
                head += ['x', 'first x'] if firsts else ['x']
            head.append('spread')
        w('| ' + ' | '.join(head) + ' |')
        w('|' + ' --- |' * len(head))
        for name in names:
            row = [name]
            base = table[name].get('cpython')
            base_ok = base is not None and 'error' not in base
            for a in arms:
                r = table[name].get(a)
                ok = r is not None and 'error' not in r
                row.append(fmt_time(median_of(r)) if ok else ('**fails**' if r else ''))
                if a != 'cpython':
                    if ok and base_ok:
                        x = median_of(r) / median_of(base)
                        fx = r['first'] / base['first'] if base['first'] else None
                        ratios[(group, a)].append(x)
                        row.append('%.1f' % x)
                        if firsts:
                            row.append('%.1f' % fx if fx else '')
                    else:
                        row += ['', ''] if firsts else ['']
                row.append('%.0f%%' % spread(r) if ok else '')
                if r is not None and not ok:
                    failures.append((name, a, r['error']))
            w('| ' + ' | '.join(row) + ' |')
        w('')
        for a in grails:
            g = geomean(ratios[(group, a)])
            if g:
                w('**%s, geometric mean over %d: %.1fx CPython.**' % (
                    ARMS[a], len(ratios[(group, a)]), g))
        w('')

    if failures:
        w('## Did not run')
        w('')
        w('| benchmark | arm | error |')
        w('| --- | --- | --- |')
        for name, a, err in failures:
            w('| %s | %s | `%s` |' % (name, ARMS[a], err.replace('|', '\\|').replace('`', "'")))
        w('')
    return '\n'.join(out) + '\n'


def tabulate(raw):
    """{name: {arm: result}} from the run's list of results.  A file that
    fails part-way keeps the results it printed; the error is charged to the
    file's label."""
    table = {}
    for r in raw:
        for x in r.get('partial', []) + ([] if 'error' in r else [r]):
            table.setdefault(x['name'], {})[r['arm']] = x
        if 'error' in r:
            label = r.get('label') or os.path.basename(r['file'])[3:-3]
            table.setdefault(label, {})[r['arm']] = r
    return table


def render(path):
    with open(path) as f:
        d = json.load(f)
    arms = list(dict.fromkeys(r['arm'] for r in d['results']))
    return report(d['environment'], arms, tabulate(d['results']), d['startup'])


def main():
    p = argparse.ArgumentParser(description=__doc__.split('\n\n')[0])
    p.add_argument('-b', '--bench', action='append', default=[],
                   help='regex on benchmark names (repeatable; default all)')
    p.add_argument('--arms', default='cpython,grail',
                   help='comma list of: ' + ', '.join(ARMS) + ' (default cpython,grail)')
    p.add_argument('--python', default='python3.14')
    p.add_argument('--grail', default=os.path.join(ROOT, 'grail'),
                   help='the grail launcher; runs in its own directory, whose\n'
                   '.setenv and .topazini pick the stone (default ./grail)')
    p.add_argument('--timeout', type=int, default=1200,
                   help='seconds per benchmark process (default 1200)')
    p.add_argument('--fast', action='store_true',
                   help='smoke test: passes --fast to each benchmark')
    p.add_argument('--no-startup', action='store_true')
    p.add_argument('--out', default=os.path.join(ROOT, 'out', 'bench'))
    p.add_argument('--list', action='store_true', help='list the benchmarks and stop')
    p.add_argument('--render', metavar='JSON',
                   help='print the report for an earlier run\'s .json and stop')
    opts, extra = p.parse_known_args()
    if opts.render:
        print(render(opts.render), end='')
        return 0
    opts.grail = os.path.abspath(opts.grail)
    opts.grail_root = os.path.dirname(opts.grail)
    opts.bench_args = (['--fast'] if opts.fast else []) + extra
    arms = [a.strip() for a in opts.arms.split(',') if a.strip()]
    for a in arms:
        if a not in ARMS:
            p.error('unknown arm %r' % a)

    runs = discover()
    if opts.bench:
        pats = [re.compile(b) for b in opts.bench]
        runs = [r for r in runs if any(pt.search(r[0]) for pt in pats)]
    if opts.list:
        for label, path, args in runs:
            print('%-28s %s %s' % (label, os.path.relpath(path, ROOT), ' '.join(args)))
        return 0
    if not runs:
        p.error('no benchmark matches')

    env = environment(opts, arms)
    print('%s: %s, CPython %s, %s' % (env['host'], env['cpu'], env['cpython'],
                                     env.get('grail', '')), flush=True)
    starts = {} if opts.no_startup else {a: startup(a, opts) for a in arms}

    raw = []
    for label, path, args in runs:
        for a in arms:
            results = run_one(a, opts, label, path, args)
            raw += [dict(r, arm=a, label=label, file=os.path.relpath(path, ROOT))
                    for r in results]
            shown = ', '.join(
                '%s %s' % (x['name'], fmt_time(median_of(x))) if 'error' not in x
                else 'FAILED: %s' % x['error'] for x in results)
            print('  %-24s %-11s %s' % (label, a, shown), flush=True)

    env['loadavg_end'] = os.getloadavg()[0]
    text = report(env, arms, tabulate(raw), starts)
    print()
    print(text)
    os.makedirs(opts.out, exist_ok=True)
    stem = os.path.join(opts.out, '%s-%s' % (
        env['host'], datetime.datetime.now().strftime('%Y%m%d-%H%M%S')))
    with open(stem + '.md', 'w') as f:
        f.write(text)
    with open(stem + '.json', 'w') as f:
        json.dump({'environment': env, 'startup': starts, 'results': raw}, f, indent=1)
    print('wrote %s.md and .json' % stem)
    return 0


if __name__ == '__main__':
    sys.exit(main())
