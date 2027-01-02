"""An except clause that takes a RecursionError has the stack to itself (#1261).

The clause runs when the frames of the recursion are gone, as in CPython, so it
can format the traceback, call deeply, or start and catch a second recursion.
"""

import sys
import traceback


def runaway(n=0):
    return runaway(n + 1)


def mutual_a(n):
    return mutual_b(n + 1)


def mutual_b(n):
    return [mutual_a(n + 1)]


class Runaway:
    def __repr__(self):
        return repr([self])

    def __getattr__(self, name):
        return getattr(self, name + 'x')


def deep(n):
    return 0 if n == 0 else 1 + deep(n - 1)


def caught(function):
    """The name of what function raises, caught by a clause of its own."""
    try:
        function()
    except RecursionError as e:
        return type(e).__name__
    return 'returned'


def second_runaway():
    try:
        runaway()
    except RecursionError:
        return [caught(runaway), caught(runaway), caught(lambda: mutual_a(0))]


def nested_clauses():
    names = []
    try:
        runaway()
    except RecursionError:
        names.append('first')
        try:
            runaway()
        except RecursionError:
            names.append('second')
            try:
                runaway()
            except RecursionError:
                names.append('third')
    return names


def deep_call():
    try:
        runaway()
    except RecursionError:
        return deep(600)


def format_exc():
    try:
        runaway()
    except RecursionError:
        lines = traceback.format_exc().splitlines()
    return [lines[0], lines[-1], any('repeated' in line for line in lines), len(lines) > 8]


def extract_tb():
    try:
        runaway()
    except RecursionError as e:
        entries = traceback.extract_tb(e.__traceback__)
    return [entries[0].name, entries[-1].name, len(entries) > 500]


def bare_except():
    try:
        runaway()
    except:
        return [sys.exc_info()[0].__name__, caught(runaway), deep(600)]


def base_exception():
    try:
        mutual_a(0)
    except BaseException as e:
        return [type(e).__name__, str(e)[:32], caught(runaway)]


def second_clause():
    try:
        runaway()
    except KeyError:
        return 'wrong clause'
    except (ValueError, RecursionError):
        return [caught(runaway), deep(600)]


def through_the_repr():
    try:
        repr(Runaway())
    except RecursionError:
        return [caught(lambda: repr(Runaway())), deep(600)]


def through_getattr():
    try:
        Runaway().name
    except RecursionError:
        return [caught(lambda: Runaway().name), deep(600)]


def raised_again():
    try:
        try:
            runaway()
        except RecursionError as e:
            first = e
            raise
    except RecursionError as e:
        return [e is first, caught(runaway)]


def raised_from():
    try:
        try:
            runaway()
        except RecursionError as e:
            raise ValueError('too deep') from e
    except ValueError as e:
        return [str(e), type(e.__cause__).__name__, caught(runaway)]


def the_finally_ran_once():
    seen = []

    def body():
        try:
            runaway()
        finally:
            seen.append(sys.exc_info()[0].__name__)

    try:
        body()
    except RecursionError:
        seen.append(caught(runaway))
    return seen


def the_else_did_not_run():
    try:
        runaway()
    except RecursionError:
        r = [caught(runaway)]
    else:
        r = ['else']
    return r


def in_a_loop():
    n = 0
    for i in range(6):
        try:
            runaway()
        except RecursionError:
            n += 1
            continue
        n = -100
    return n


def return_from_the_clause():
    for i in range(3):
        try:
            runaway()
        except RecursionError:
            return [i, caught(runaway)]


def generator():
    try:
        runaway()
    except RecursionError:
        yield caught(runaway)
        yield deep(600)


def no_exception_is_left():
    second_runaway()
    return sys.exc_info()


def variables_of_the_recursion():
    try:
        runaway()
    except RecursionError as e:
        tb = e.__traceback__
        tb = tb.tb_next
        first = tb.tb_frame.f_locals['n']
        tb = tb.tb_next
        return [first, tb.tb_frame.f_locals['n']]


r = {
    'a second runaway in the clause': second_runaway(),
    'clauses inside clauses': nested_clauses(),
    'a deep call in the clause': deep_call(),
    'traceback.format_exc in the clause': format_exc(),
    'traceback.extract_tb in the clause': extract_tb(),
    'a bare except': bare_except(),
    'except BaseException': base_exception(),
    'the second clause': second_clause(),
    'recursion through repr': through_the_repr(),
    'recursion through getattr': through_getattr(),
    'raised again': raised_again(),
    'raised from': raised_from(),
    'a finally on the way': the_finally_ran_once(),
    'the else clause': the_else_did_not_run(),
    'in a loop': in_a_loop(),
    'return from the clause': return_from_the_clause(),
    'in a generator': list(generator()),
    'no exception is left': no_exception_is_left(),
    'variables of the recursion': variables_of_the_recursion(),
}

# CPython 3.14.
EXPECTED = {
    'a second runaway in the clause': ['RecursionError', 'RecursionError', 'RecursionError'],
    'clauses inside clauses': ['first', 'second', 'third'],
    'a deep call in the clause': 600,
    'traceback.format_exc in the clause': [
        'Traceback (most recent call last):',
        'RecursionError: maximum recursion depth exceeded',
        True,
        True,
    ],
    'traceback.extract_tb in the clause': ['extract_tb', 'runaway', True],
    'a bare except': ['RecursionError', 'RecursionError', 600],
    'except BaseException': [
        'RecursionError',
        'maximum recursion depth exceeded',
        'RecursionError',
    ],
    'the second clause': ['RecursionError', 600],
    'recursion through repr': ['RecursionError', 600],
    'recursion through getattr': ['RecursionError', 600],
    'raised again': [True, 'RecursionError'],
    'raised from': ['too deep', 'RecursionError', 'RecursionError'],
    'a finally on the way': ['RecursionError', 'RecursionError'],
    'the else clause': ['RecursionError'],
    'in a loop': 6,
    'return from the clause': [0, 'RecursionError'],
    'in a generator': ['RecursionError', 600],
    'no exception is left': (None, None, None),
    'variables of the recursion': [0, 1],
}


def mismatches():
    """The names of the checks whose result is not CPython's."""
    return sorted(
        k for k in set(r) | set(EXPECTED) if k not in r or k not in EXPECTED or r[k] != EXPECTED[k]
    )


if __name__ == '__main__':
    for k in EXPECTED:
        actual = r.get(k, 'missing')
        print('%-4s %s: %r' % ('OK' if actual == EXPECTED[k] else 'FAIL', k, actual))
    for extra in sorted(set(r) - set(EXPECTED)):
        print('FAIL %s is not in EXPECTED' % extra)
