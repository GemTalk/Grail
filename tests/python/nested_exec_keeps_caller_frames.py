"""A traceback through an exec() nested in another exec() or eval() keeps
every frame, up to and including the one that caught it (#3044).

exec() handles every exception leaving its body so that it can write the
body's bindings back first (#1695), and then passes it on.  A handler reached
by ``pass`` runs from a different kernel frame than the first handler tried,
and Grail looked only for the first kind, so it took exec's own handler for
the catcher.  The walk then stopped at the first frame outside it named like
the real catcher.  A catcher at module level is named ``<module>``, like
every exec'd body, so with two exec bodies on the stack the traceback ended
at the outer one: the module, and any function between it and the exec, were
gone.  A single exec was spared only because no ``<module>`` frame lies
between it and the real catcher.

A try/finally in exec'd code lost the same frame even without nesting: the
finally re-raises after its frames have unwound, and the catcher was then
found by name alone.  Generators re-raise into their consumer the same way.

A bare ``raise`` in exec'd code, caught at module level, still loses the
module frame; that is #1506's case, and is not checked here.

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.  The checks with a ``module:`` prefix
catch at module level; the rest catch in a function.
"""

import os
import sys
import traceback


def frames(e):
    """(file, line, name) for every frame, with this file shown as 'here'."""
    out = []
    for fs in traceback.extract_tb(e.__traceback__):
        name = os.path.basename(fs.filename)
        if fs.filename == __file__ or name == os.path.basename(__file__):
            name = 'here'
        out.append((name, fs.lineno, fs.name))
    return out


RESULTS = {}

# -- caught at module level ---------------------------------------------------

try:
    exec("1/0", {})
except ZeroDivisionError as e:
    RESULTS['module: a single exec'] = frames(e)

try:
    exec("exec('1/0')", {})
except ZeroDivisionError as e:
    RESULTS['module: exec in exec'] = frames(e)

try:
    exec("eval('1/0')", {})
except ZeroDivisionError as e:
    RESULTS['module: eval of a string in exec'] = frames(e)

try:
    eval("exec('1/0')", {})
except ZeroDivisionError as e:
    RESULTS['module: exec in eval'] = frames(e)

try:
    eval("eval('1/0')", {})
except ZeroDivisionError as e:
    RESULTS['module: eval in eval'] = frames(e)

try:
    exec("eval(compile('1/0', 'sums.py', 'eval'))", {})
except ZeroDivisionError as e:
    RESULTS['module: eval of compile() in exec'] = frames(e)

try:
    exec("exec(compile('1/0', 'sums.py', 'exec'))", {})
except ZeroDivisionError as e:
    RESULTS['module: exec of compile() in exec'] = frames(e)

try:
    exec(compile("exec(compile('1/0', 'inner.py', 'exec'))", 'outer.py', 'exec'), {})
except ZeroDivisionError as e:
    RESULTS['module: compile() at both levels'] = frames(e)

try:
    exec("exec('def f():\\n    return 1/0\\nf()')", {})
except ZeroDivisionError as e:
    RESULTS['module: a def in exec in exec'] = frames(e)

try:
    exec("exec(\"exec('1/0')\")", {})
except ZeroDivisionError as e:
    RESULTS['module: three deep'] = frames(e)

try:
    exec("x = 1\nexec('y = 2\\n1/0')", {})
except ZeroDivisionError as e:
    RESULTS['module: a statement before each raise'] = frames(e)


def calls_nested_exec():
    exec("exec('1/0')", {})


try:
    calls_nested_exec()
except ZeroDivisionError as e:
    RESULTS['module: nested exec in a def'] = frames(e)


def calls_exec_in_eval():
    eval("exec('1/0')", {})


try:
    calls_exec_in_eval()
except ZeroDivisionError as e:
    RESULTS['module: exec in eval in a def'] = frames(e)


def outer_def():
    calls_nested_exec()


try:
    outer_def()
except ZeroDivisionError as e:
    RESULTS['module: two defs above a nested exec'] = frames(e)


def gen_with_nested_exec():
    yield 1
    exec("exec('1/0')", {})


try:
    list(gen_with_nested_exec())
except ZeroDivisionError as e:
    RESULTS['module: nested exec in a generator'] = frames(e)

def gen_with_single_exec():
    yield 1
    exec("1/0", {})


try:
    list(gen_with_single_exec())
except ZeroDivisionError as e:
    RESULTS['module: a single exec in a generator'] = frames(e)

# The class body's own frame is left out: the text arm has none yet (#2348).
try:
    class InAClassBody:
        exec("exec('1/0')")
except ZeroDivisionError as e:
    RESULTS['module: nested exec in a class body'] = [
        f for f in frames(e) if f[2] != 'InAClassBody']

try:
    exec("try:\n    1/0\nfinally:\n    pass", {})
except ZeroDivisionError as e:
    RESULTS['module: through a try/finally in a single exec'] = frames(e)

try:
    exec("try:\n    exec('1/0')\nfinally:\n    pass", {})
except ZeroDivisionError as e:
    RESULTS['module: through a try/finally in the outer exec'] = frames(e)

try:
    exec("exec('1/0')", {})
except ZeroDivisionError as e:
    RESULTS['module: the rendered traceback'] = [
        entry.strip().splitlines()[0].split(', ')[1:]
        for entry in traceback.format_tb(e.__traceback__)]

try:
    exec("exec('1/0')", {})
except ZeroDivisionError as e:
    tb = e.__traceback__
    chain = []
    while tb is not None:
        chain.append((tb.tb_lineno, tb.tb_frame.f_code.co_name))
        tb = tb.tb_next
    RESULTS['module: tb_next chain'] = chain

# -- caught in a function -----------------------------------------------------


def catch(fn):
    try:
        fn()
    except ZeroDivisionError as e:
        return frames(e)
    return 'no error'


RESULTS['function: exec in exec'] = catch(lambda: exec("exec('1/0')", {}))
RESULTS['function: exec in eval'] = catch(lambda: eval("exec('1/0')", {}))
RESULTS['function: three deep'] = catch(lambda: exec("exec(\"exec('1/0')\")", {}))


def same_name():
    """The catcher's name is also the name of a def the exec'd code runs,
    and that def calls an inner exec.  The exec'd ``same_name`` frame lies
    outside the inner exec, so it was taken for the catcher."""
    try:
        exec("def same_name():\n    exec('1/0')\nsame_name()", {})
    except ZeroDivisionError as e:
        return frames(e)


RESULTS['function: an exec\'d def named like the catcher'] = same_name()


def caught_inside_the_outer_exec():
    g = {'frames': frames}
    exec("try:\n    exec('1/0')\nexcept ZeroDivisionError as e:\n    r = frames(e)", g)
    return g['r']


RESULTS['an exec\'d body catches'] = caught_inside_the_outer_exec()


EXPECTED = {
    'module: a single exec': [('here', 48, '<module>'), ('<string>', 1, '<module>')],
    'module: exec in exec': [('here', 53, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: eval of a string in exec': [('here', 58, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: exec in eval': [('here', 63, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: eval in eval': [('here', 68, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: eval of compile() in exec': [('here', 73, '<module>'), ('<string>', 1, '<module>'), ('sums.py', 1, '<module>')],
    'module: exec of compile() in exec': [('here', 78, '<module>'), ('<string>', 1, '<module>'), ('sums.py', 1, '<module>')],
    'module: compile() at both levels': [('here', 83, '<module>'), ('outer.py', 1, '<module>'), ('inner.py', 1, '<module>')],
    'module: a def in exec in exec': [('here', 88, '<module>'), ('<string>', 1, '<module>'), ('<string>', 3, '<module>'), ('<string>', 2, 'f')],
    'module: three deep': [('here', 93, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: a statement before each raise': [('here', 98, '<module>'), ('<string>', 2, '<module>'), ('<string>', 2, '<module>')],
    'module: nested exec in a def': [('here', 108, '<module>'), ('here', 104, 'calls_nested_exec'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: exec in eval in a def': [('here', 118, '<module>'), ('here', 114, 'calls_exec_in_eval'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: two defs above a nested exec': [('here', 128, '<module>'), ('here', 124, 'outer_def'), ('here', 104, 'calls_nested_exec'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: nested exec in a generator': [('here', 139, '<module>'), ('here', 135, 'gen_with_nested_exec'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: a single exec in a generator': [('here', 149, '<module>'), ('here', 145, 'gen_with_single_exec'), ('<string>', 1, '<module>')],
    'module: nested exec in a class body': [('here', 155, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'module: through a try/finally in a single exec': [('here', 162, '<module>'), ('<string>', 2, '<module>')],
    'module: through a try/finally in the outer exec': [('here', 167, '<module>'), ('<string>', 2, '<module>'), ('<string>', 1, '<module>')],
    'module: the rendered traceback': [['line 172', 'in <module>'], ['line 1', 'in <module>'], ['line 1', 'in <module>']],
    'module: tb_next chain': [(179, '<module>'), (1, '<module>'), (1, '<module>')],
    'function: exec in exec': [('here', 193, 'catch'), ('here', 199, '<lambda>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'function: exec in eval': [('here', 193, 'catch'), ('here', 200, '<lambda>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    'function: three deep': [('here', 193, 'catch'), ('here', 201, '<lambda>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>'), ('<string>', 1, '<module>')],
    "function: an exec'd def named like the catcher": [('here', 209, 'same_name'), ('<string>', 3, '<module>'), ('<string>', 2, 'same_name'), ('<string>', 1, '<module>')],
    "an exec'd body catches": [('<string>', 2, '<module>'), ('<string>', 1, '<module>')],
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
            if v is True:
                print('OK', k)
            else:
                print('FAIL', k, v)
