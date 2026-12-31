"""Fixture: the traceback of an exception CAUGHT inside exec'd code.

An exception that LEAVES an exec has always had its frames on both of
Grail's arms.  One caught inside the exec'd code is another matter: the
except clause that catches it is the one that records the catching frame,
and in exec'd code that frame is the doit's own ``<module>``, or a def the
doit made.  Plan P5.2 built doits through IR; the IR except clause at the
top of a doit had no frame to name, and ``e.__traceback__`` was None there.

Each check runs a piece of source through ``exec(compile(src, FILE,
'exec'), ns)`` and reads, inside the exec'd code, what CPython reports:
the frames ``traceback.extract_tb`` gives (name and line), the code's file
name, ``tb_lineno``, ``sys.exc_info()``, a re-raise, a chained exception's
context, a caught exception in a def, a nested try, a generator, a with
statement's ``__exit__`` and an ``except*``.  The frames named are the
exec'd code's own, whose lines are the source's, so the expected values do
not depend on where this file puts them.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""

import sys

FILE = 'doit_tb.py'

RESULTS = {}


def run(src, **extra):
    ns = {'__name__': 'doit'}
    ns.update(extra)
    try:
        exec(compile(src, FILE, 'exec'), ns)
    except BaseException as e:
        return 'escaped %s: %s' % (type(e).__name__, e)
    return ns.get('r', '<unset>')


PRELUDE = 'import sys, traceback\n'


def frames_src(expr='e'):
    return ('[(f.name, f.lineno) for f in traceback.extract_tb(%s.__traceback__)'
            ' if f.filename == %r]' % (expr, FILE))


# 1. Caught at the top of the doit.
RESULTS['top level, division'] = run(PRELUDE + (
    "try:\n"
    "    1 / 0\n"
    "except ZeroDivisionError as e:\n"
    "    r = %s\n") % frames_src())

RESULTS['top level, tb_lineno and co_name'] = run(PRELUDE + (
    "try:\n"
    "    x = 1\n"
    "    [][x]\n"
    "except IndexError as e:\n"
    "    tb = e.__traceback__\n"
    "    r = (tb.tb_lineno, tb.tb_frame.f_code.co_name, tb.tb_frame.f_code.co_filename, tb.tb_next)\n"))

RESULTS['top level, raised in a def the doit made'] = run(PRELUDE + (
    "def inner():\n"
    "    raise ValueError('v')\n"
    "def outer():\n"
    "    return inner()\n"
    "try:\n"
    "    outer()\n"
    "except ValueError as e:\n"
    "    r = %s\n") % frames_src())

RESULTS['top level, sys.exc_info'] = run(PRELUDE + (
    "try:\n"
    "    {}['k']\n"
    "except KeyError:\n"
    "    t, v, tb = sys.exc_info()\n"
    "    r = (t.__name__, tb is v.__traceback__, tb.tb_lineno)\n"))

# 2. Caught inside a def the doit made.
RESULTS['in a def'] = run(PRELUDE + (
    "def f():\n"
    "    try:\n"
    "        int('x')\n"
    "    except ValueError as e:\n"
    "        return %s\n"
    "r = f()\n") % frames_src())

RESULTS['in a def, raised deeper'] = run(PRELUDE + (
    "def g(n):\n"
    "    if n == 0:\n"
    "        raise RuntimeError('bottom')\n"
    "    return g(n - 1)\n"
    "def f():\n"
    "    try:\n"
    "        g(2)\n"
    "    except RuntimeError as e:\n"
    "        return %s\n"
    "r = f()\n") % frames_src())

RESULTS['nested try in a def'] = run(PRELUDE + (
    "def f():\n"
    "    try:\n"
    "        try:\n"
    "            1 / 0\n"
    "        except ZeroDivisionError as inner:\n"
    "            first = %s\n"
    "            raise KeyError('k')\n"
    "    except KeyError as e:\n"
    "        return (first, %s, %s)\n"
    "r = f()\n") % (frames_src('inner'), frames_src(), frames_src('e.__context__')))

RESULTS['in a nested def'] = run(PRELUDE + (
    "def f():\n"
    "    def g():\n"
    "        try:\n"
    "            None.x\n"
    "        except AttributeError as e:\n"
    "            return %s\n"
    "    return g()\n"
    "r = f()\n") % frames_src())

RESULTS['in a lambda-called def'] = run(PRELUDE + (
    "def boom():\n"
    "    raise TypeError('t')\n"
    "def f(cb):\n"
    "    try:\n"
    "        cb()\n"
    "    except TypeError as e:\n"
    "        return %s\n"
    "r = f(lambda: boom())\n") % frames_src())

# 3. Re-raise.
RESULTS['bare re-raise caught at the top'] = run(PRELUDE + (
    "def f():\n"
    "    try:\n"
    "        1 / 0\n"
    "    except ZeroDivisionError:\n"
    "        raise\n"
    "try:\n"
    "    f()\n"
    "except ZeroDivisionError as e:\n"
    "    r = %s\n") % frames_src())

RESULTS['re-raise of the bound name'] = run(PRELUDE + (
    "def f():\n"
    "    try:\n"
    "        1 / 0\n"
    "    except ZeroDivisionError as exc:\n"
    "        raise exc\n"
    "try:\n"
    "    f()\n"
    "except ZeroDivisionError as e:\n"
    "    r = %s\n") % frames_src())

RESULTS['raise from, the cause keeps its frames'] = run(PRELUDE + (
    "def f():\n"
    "    try:\n"
    "        [].pop()\n"
    "    except IndexError as exc:\n"
    "        raise LookupError('wrapped') from exc\n"
    "try:\n"
    "    f()\n"
    "except LookupError as e:\n"
    "    r = (%s, %s)\n") % (frames_src(), frames_src('e.__cause__')))

RESULTS['re-raised out of the doit'] = run(PRELUDE + (
    "try:\n"
    "    1 / 0\n"
    "except ZeroDivisionError as e:\n"
    "    seen = %s\n"
    "    raise\n") % frames_src())

# 4. The traceback as text.
RESULTS['format_exception lines'] = run(PRELUDE + (
    "def f():\n"
    "    raise ValueError('shown')\n"
    "try:\n"
    "    f()\n"
    "except ValueError as e:\n"
    "    r = [l.splitlines()[0] for l in traceback.format_exception(e) if l.startswith('  File')]\n"))

RESULTS['format_exc in the handler'] = run(PRELUDE + (
    "try:\n"
    "    raise OSError('os')\n"
    "except OSError:\n"
    "    r = traceback.format_exc().splitlines()[-1]\n"))

# 5. Other places that catch.
RESULTS['a generator catches'] = run(PRELUDE + (
    "def gen():\n"
    "    try:\n"
    "        yield 1 / 0\n"
    "    except ZeroDivisionError as e:\n"
    "        yield %s\n"
    "r = list(gen())\n") % frames_src())

class SeesTheTraceback:
    """A context manager that keeps the exec'd frames its __exit__ is handed.

    Defined here rather than in the exec'd code, so the code that uses it
    holds no class statement."""

    def __enter__(self):
        return self

    def __exit__(self, t, v, tb):
        import traceback
        self.seen = [(f.name, f.lineno) for f in traceback.extract_tb(tb)
                     if f.filename == FILE]
        return True


RESULTS['a with statement exit sees it'] = run(PRELUDE + (
    "cm = CM()\n"
    "with cm:\n"
    "    {}['missing']\n"
    "r = cm.seen\n"), CM=SeesTheTraceback)

RESULTS['except star'] = run(PRELUDE + (
    "def f():\n"
    "    raise ExceptionGroup('g', [ValueError('a')])\n"
    "try:\n"
    "    f()\n"
    "except* ValueError as eg:\n"
    "    r = %s\n") % frames_src('eg'))

RESULTS['caught in a loop, each time'] = run(PRELUDE + (
    "r = []\n"
    "for i in range(3):\n"
    "    try:\n"
    "        if i:\n"
    "            1 / 0\n"
    "        else:\n"
    "            [][0]\n"
    "    except (ZeroDivisionError, IndexError) as e:\n"
    "        r.append(%s)\n") % frames_src())

RESULTS['raised by a caller-supplied function'] = run(PRELUDE + (
    "try:\n"
    "    cb()\n"
    "except ValueError as e:\n"
    "    r = (%s, e.__traceback__.tb_next.tb_frame.f_code.co_name)\n") % frames_src(),
    cb=lambda: int('nope'))


# 6. More shapes at the top of the doit.
RESULTS['top level, nested try'] = run(PRELUDE + (
    "try:\n"
    "    try:\n"
    "        1 / 0\n"
    "    except ZeroDivisionError as inner:\n"
    "        first = %s\n"
    "        raise\n"
    "except ZeroDivisionError as e:\n"
    "    r = (first, %s)\n") % (frames_src('inner'), frames_src()))

RESULTS['top level, the frame is the namespace\'s'] = run(PRELUDE + (
    "try:\n"
    "    1 / 0\n"
    "except ZeroDivisionError as e:\n"
    "    f = e.__traceback__.tb_frame\n"
    "    r = (f.f_globals['__name__'], f.f_code.co_firstlineno, f.f_code.co_filename)\n"))

RESULTS['top level, a comprehension raises'] = run(PRELUDE + (
    "try:\n"
    "    [1 // x for x in (1, 0)]\n"
    "except ZeroDivisionError as e:\n"
    "    r = %s\n") % frames_src())

RESULTS['top level, after a finally'] = run(PRELUDE + (
    "log = []\n"
    "try:\n"
    "    try:\n"
    "        {}[1]\n"
    "    finally:\n"
    "        log.append('finally')\n"
    "except KeyError as e:\n"
    "    r = (log, %s)\n") % frames_src())


def run_mode(src, mode):
    import traceback
    ns = {'traceback': traceback}
    try:
        exec(compile(src, FILE, mode), ns)
    except Exception as e:
        import traceback
        return [(f.name, f.lineno) for f in traceback.extract_tb(e.__traceback__)
                if f.filename == FILE]
    return ns.get('r', '<unset>')


RESULTS['single mode catches'] = run_mode((
    "try:\n"
    "    1 / 0\n"
    "except ZeroDivisionError as e:\n"
    "    r = %s\n") % frames_src(), 'single')

RESULTS['an eval that raises'] = run_mode('1 / 0', 'eval')


EXPECTED = {
    'top level, division': [('<module>', 3)],
    'top level, tb_lineno and co_name': (4, '<module>', 'doit_tb.py', None),
    'top level, raised in a def the doit made': [('<module>', 7), ('outer', 5), ('inner', 3)],
    'top level, sys.exc_info': ('KeyError', True, 3),
    'in a def': [('f', 4)],
    'in a def, raised deeper': [('f', 8), ('g', 5), ('g', 5), ('g', 4)],
    'nested try in a def': ([('f', 5)], [('f', 8)], [('f', 5)]),
    'in a nested def': [('g', 5)],
    'in a lambda-called def': [('f', 6), ('<lambda>', 9), ('boom', 3)],
    'bare re-raise caught at the top': [('<module>', 8), ('f', 4)],
    're-raise of the bound name': [('<module>', 8), ('f', 6), ('f', 4)],
    'raise from, the cause keeps its frames': ([('<module>', 8), ('f', 6)], [('f', 4)]),
    're-raised out of the doit': 'escaped ZeroDivisionError: division by zero',
    'format_exception lines': [
        '  File "doit_tb.py", line 5, in <module>',
        '  File "doit_tb.py", line 3, in f'],
    'format_exc in the handler': 'OSError: os',
    'a generator catches': [[('gen', 4)]],
    'a with statement exit sees it': [('<module>', 4)],
    'except star': [('<module>', 5), ('f', 3)],
    'caught in a loop, each time': [[('<module>', 8)], [('<module>', 6)], [('<module>', 6)]],
    'raised by a caller-supplied function': ([('<module>', 3)], '<lambda>'),
    'top level, nested try': ([('<module>', 4)], [('<module>', 4)]),
    "top level, the frame is the namespace's": ('doit', 1, 'doit_tb.py'),
    'top level, a comprehension raises': [('<module>', 3)],
    'top level, after a finally': (['finally'], [('<module>', 5)]),
    'single mode catches': [('<module>', 2)],
    'an eval that raises': [('<module>', 1)],
}

CHECKS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,) for k, v in RESULTS.items()}


def mismatches():
    return [k + ' ' + v for k, v in CHECKS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in RESULTS.items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in CHECKS.items():
            print('%-4s %s' % ('OK' if v is True else 'FAIL', k), '' if v is True else v)
