"""A chained comparison in an interactive statement runs, as in CPython.

``compile(src, f, 'single')`` echoes each expression statement's value
through sys.displayhook.  Grail does that by wrapping the value in a call
before codegen, and it linked the new call to its parent before the tree
had any parents.  A chained comparison allocates its temps when it is
linked, so in ``1 < 2 < 3`` it asked a nil parent for one.  The program
then stopped with ``UndefinedObject does not understand #allocateTemp``,
which no except clause could catch (GemTalk/Grail#2754).  Doctest compiles
every example in 'single' mode, so an example such as ``>>> 0 < x < 3``
stopped the whole run.

Each check compiles one source in 'single' mode, runs it, and records what
sys.displayhook was given and any exception.  The middle operand of a chain
is evaluated once, and the count of calls is part of the answer.

CONTROLS are what already worked: a chain in an assignment, one comparison,
and a chain compiled in 'exec' and 'eval' mode.

Every EXPECTED value was produced by running this file under CPython 3.14.10
(``--emit``), not written by hand.
"""

import doctest
import sys

calls = []


def g(v):
    calls.append(v)
    return v


def run(src, mode='single'):
    shown = []
    old = sys.displayhook
    sys.displayhook = shown.append
    del calls[:]
    ns = {'g': g, 'f': lambda v: ('f', v), 'b': [1, 2], 'c': [[1, 2], 3]}
    try:
        code = compile(src, '<single>', mode)
        if mode == 'eval':
            shown.append(eval(code, ns))
        else:
            exec(code, ns)
        outcome = 'ok'
    except Exception as e:
        outcome = '%s: %s' % (type(e).__name__, e)
    finally:
        sys.displayhook = old
    return [shown, list(calls), outcome]


SOURCES = [
    '1 < 2 < 3',
    '(1 < 2 < 3)',
    'f(1 < 2 < 3)',
    '[1 < 2 < 3]',
    '3 > 2 > 1 > 0',
    '1 < 2 > 5',
    '1 in b in c',
    '0 not in b not in c',
    'None is None is not b',
    'not 1 < 2 < 3',
    '1 < 2 < 3 and 3 > 2 > 1',
    '0 < g(5) < 10',
    '0 < g(50) < 10',
    '0 < g(5) < g(10) < 20',
    '1 < 2 < 3; 3 < 2 < 1',
    'for i in range(4): 0 < i < 3\n',
    'if True: 1 < 2 < 3\n',
    'while True:\n    1 < 2 < 3\n    break\n',
    'try:\n    1 < 2 < 3\nfinally:\n    pass\n',
    'with open(__import__("os").devnull) as fh: 1 < 2 < 3\n',
    '[0 < x < 3 for x in range(4)]',
    '{x: 0 < x < 3 for x in range(3)}',
    '(lambda: 1 < 2 < 3)()',
    'f"{1 < 2 < 3}"',
    '(1 < 2 < 3) if (0 < 1 < 2) else None',
    '0 < (y := 5) < 10',
    '1 < "a" < 3',
    # controls
    '1 < 2',
    'x = 1 < 2 < 3',
    'def h(): return 1 < 2 < 3\n',
]


DOCTEST = '''
>>> x = 2
>>> 0 < x < 3
True
>>> 0 < x < 1
False
>>> [0 < i < 2 for i in range(3)]
[False, True, False]
'''


def _results():
    out = {}
    for src in SOURCES:
        out[src] = run(src)
    out['exec: 1 < 2 < 3'] = run('1 < 2 < 3', 'exec')
    out['eval: 1 < 2 < 3'] = run('1 < 2 < 3', 'eval')
    test = doctest.DocTestParser().get_doctest(DOCTEST, {}, 'chained', None, 0)
    runner = doctest.DocTestRunner(verbose=False)
    runner.run(test, out=lambda s: None)
    out['doctest'] = [runner.failures, runner.tries]
    return out


EXPECTED = {
    '1 < 2 < 3': [[True], [], 'ok'],
    '(1 < 2 < 3)': [[True], [], 'ok'],
    'f(1 < 2 < 3)': [[('f', True)], [], 'ok'],
    '[1 < 2 < 3]': [[[True]], [], 'ok'],
    '3 > 2 > 1 > 0': [[True], [], 'ok'],
    '1 < 2 > 5': [[False], [], 'ok'],
    '1 in b in c': [[True], [], 'ok'],
    '0 not in b not in c': [[False], [], 'ok'],
    'None is None is not b': [[True], [], 'ok'],
    'not 1 < 2 < 3': [[False], [], 'ok'],
    '1 < 2 < 3 and 3 > 2 > 1': [[True], [], 'ok'],
    '0 < g(5) < 10': [[True], [5], 'ok'],
    '0 < g(50) < 10': [[False], [50], 'ok'],
    '0 < g(5) < g(10) < 20': [[True], [5, 10], 'ok'],
    '1 < 2 < 3; 3 < 2 < 1': [[True, False], [], 'ok'],
    'for i in range(4): 0 < i < 3\n': [[False, True, True, False], [], 'ok'],
    'if True: 1 < 2 < 3\n': [[True], [], 'ok'],
    'while True:\n    1 < 2 < 3\n    break\n': [[True], [], 'ok'],
    'try:\n    1 < 2 < 3\nfinally:\n    pass\n': [[True], [], 'ok'],
    'with open(__import__("os").devnull) as fh: 1 < 2 < 3\n': [[True], [], 'ok'],
    '[0 < x < 3 for x in range(4)]': [[[False, True, True, False]], [], 'ok'],
    '{x: 0 < x < 3 for x in range(3)}': [[{0: False, 1: True, 2: True}], [], 'ok'],
    '(lambda: 1 < 2 < 3)()': [[True], [], 'ok'],
    'f"{1 < 2 < 3}"': [['True'], [], 'ok'],
    '(1 < 2 < 3) if (0 < 1 < 2) else None': [[True], [], 'ok'],
    '0 < (y := 5) < 10': [[True], [], 'ok'],
    '1 < "a" < 3': [[], [], "TypeError: '<' not supported between instances of 'int' and 'str'"],
    '1 < 2': [[True], [], 'ok'],
    'x = 1 < 2 < 3': [[], [], 'ok'],
    'def h(): return 1 < 2 < 3\n': [[], [], 'ok'],
    'exec: 1 < 2 < 3': [[], [], 'ok'],
    'eval: 1 < 2 < 3': [[True], [], 'ok'],
    'doctest': [0, 4],
}

RESULTS = {k: (v == EXPECTED.get(k)) or 'got: %r' % (v,)
           for k, v in _results().items()}


def mismatches():
    return [k + ' ' + v for k, v in RESULTS.items() if v is not True]


if __name__ == '__main__':
    if sys.argv[1:] == ['--emit']:
        for k, v in _results().items():
            print('    %r: %r,' % (k, v))
    else:
        for k, v in RESULTS.items():
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
