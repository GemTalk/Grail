"""Errors about a name spelled ``_`` quote it as ``_``.

Grail's parser gives ``_`` an internal spelling, ``___unused___`` and its
numbered variants, and the duplicate-argument SyntaxError and the
unbound-local and unbound-free errors quoted that spelling: ``duplicate
argument '___unused___' in function definition'' where CPython says '_'
(#2811).

Every EXPECTED value was produced by running this file under CPython 3.14
(``--emit``), not written by hand.
"""

import sys


def observe(f):
    try:
        return f()
    except Exception as e:
        return '%s: %s' % (type(e).__name__, e)


def compiled(src):
    try:
        compile(src, 's', 'exec')
        return 'compiled'
    except SyntaxError as e:
        return e.msg


def name_error(f):
    try:
        f()
        return 'no error'
    except NameError as e:
        return (type(e).__name__, str(e), e.name)


RESULTS = {}

RESULTS['duplicate parameter'] = compiled('def f(_, _): pass')
RESULTS['duplicate lambda parameter'] = compiled('lambda _, _: 0')
RESULTS['duplicate keyword-only and **'] = compiled('def f(*, _=1, **_): pass')
RESULTS['duplicate ordinary name'] = compiled('def f(a, a): pass')


def read_before_assignment():
    print(_)
    _ = 1


def delete_before_assignment():
    del _
    _ = 1


def free_before_assignment():
    def inner():
        return _
    r = inner()
    _ = 1
    return r


def ordinary_before_assignment():
    print(a)
    a = 1


class Holder:
    def method(self):
        print(_)
        _ = 1


RESULTS['unbound local'] = name_error(read_before_assignment)
RESULTS['unbound local deleted'] = name_error(delete_before_assignment)
RESULTS['unbound free variable'] = name_error(free_before_assignment)
RESULTS['unbound local in a method'] = name_error(lambda: Holder().method())
RESULTS['unbound ordinary local'] = name_error(ordinary_before_assignment)


def run_in_exec(src):
    def run():
        exec(src, {})
    return name_error(run)


RESULTS['unbound local, exec'] = run_in_exec(
    'def g():\n    print(_)\n    _ = 1\ng()\n')
RESULTS['unbound free variable, exec'] = run_in_exec(
    'def g():\n    def h():\n        return _\n    h()\n    _ = 1\ng()\n')
RESULTS['undefined global, exec'] = run_in_exec('print(_)\n')


EXPECTED = {
    'duplicate parameter': "duplicate argument '_' in function definition",
    'duplicate lambda parameter': "duplicate argument '_' in function definition",
    'duplicate keyword-only and **': "duplicate argument '_' in function definition",
    'duplicate ordinary name': "duplicate argument 'a' in function definition",
    'unbound local': ('UnboundLocalError', "cannot access local variable '_' where it is not associated with a value", None),
    'unbound local deleted': ('UnboundLocalError', "cannot access local variable '_' where it is not associated with a value", None),
    'unbound free variable': ('NameError', "cannot access free variable '_' where it is not associated with a value in enclosing scope", '_'),
    'unbound local in a method': ('UnboundLocalError', "cannot access local variable '_' where it is not associated with a value", None),
    'unbound ordinary local': ('UnboundLocalError', "cannot access local variable 'a' where it is not associated with a value", None),
    'unbound local, exec': ('UnboundLocalError', "cannot access local variable '_' where it is not associated with a value", None),
    'unbound free variable, exec': ('NameError', "cannot access free variable '_' where it is not associated with a value in enclosing scope", '_'),
    'undefined global, exec': ('NameError', "name '_' is not defined", '_'),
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
