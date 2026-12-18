"""Fixture: a PEP 695 annotation scope's frame and code object are named
``<generic parameters of C>`` (#2440).

The parser rewrites a generic class, def or type alias into a scope function
named ``___generic_parameters_of_C___``, and its frames, tracebacks and code
object took that name.  CPython's is ``<generic parameters of C>``, in
co_name and as the last part of co_qualname.  Checked through code that runs
in the scope itself -- a base, a class keyword -- or, for a generic def,
outside it, where its defaults are evaluated --
so every check holds on both arms (the text arm has no class-body frame of its
own, decision D3 of the P4.4 design), at module level, in an ``if'' and a
``try'', in a function and in a class body.

Every check here holds under CPython 3.14, which is what makes it evidence.
"""
import sys
import traceback

r = {}


def caller():
    code = sys._getframe(1).f_code
    return (code.co_name, code.co_qualname)


def base_from(found):
    class Base:
        pass
    Base.found = found
    return Base


class Top[T](base_from(caller())):
    pass


r['module'] = Top.found

if True:
    class InIf[T](base_from(caller())):
        pass
r['in_if'] = InIf.found

try:
    class InTry[T](base_from(caller())):
        pass
except Exception:
    pass
r['in_try'] = InTry.found


def local():
    class Local[T](base_from(caller())):
        pass
    return Local.found


r['function'] = local()


class Outer:
    class Inner[T](base_from(caller())):
        pass


r['class_body'] = Outer.Inner.found


def boom():
    raise KeyError('scope')


def frames(make):
    try:
        make()
    except KeyError as e:
        return [fs.name for fs in traceback.extract_tb(e.__traceback__)][2:]
    return None


def make_class():
    class Bad[T](boom()):
        pass


def make_keyword():
    class Kw[T](metaclass=boom()):
        pass


r['traceback_base'] = frames(make_class)
r['traceback_keyword'] = frames(make_keyword)


def generic[T](a=base_from(caller())):
    return a


r['generic_def'] = generic().found


def scope_code():
    class Probe[T](base_from(sys._getframe(0).f_code)):
        pass
    return Probe.found


code = scope_code()
r['code_object'] = (code.co_name, code.co_qualname)


EXPECTED = {
    'module': ('<generic parameters of Top>', '<generic parameters of Top>'),
    'in_if': ('<generic parameters of InIf>', '<generic parameters of InIf>'),
    'in_try': ('<generic parameters of InTry>', '<generic parameters of InTry>'),
    'function': ('<generic parameters of Local>', 'local.<locals>.<generic parameters of Local>'),
    'class_body': ('<generic parameters of Inner>', 'Outer.<generic parameters of Inner>'),
    'traceback_base': ['<generic parameters of Bad>', 'boom'],
    'traceback_keyword': ['<generic parameters of Kw>', 'boom'],
    'generic_def': ('<module>', '<module>'),
    'code_object': ('<generic parameters of Probe>',
                    'scope_code.<locals>.<generic parameters of Probe>'),
}

DISAGREEMENTS = sorted(k for k in EXPECTED if r.get(k, '<missing>') != EXPECTED[k])
SUMMARY = '%d checks, %d disagreeing %r, keys match: %s' % (
    len(EXPECTED), len(DISAGREEMENTS), DISAGREEMENTS, sorted(r) == sorted(EXPECTED))


if __name__ == '__main__':
    for key in EXPECTED:
        actual = r.get(key, '<missing>')
        print('%-5s %-20s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(SUMMARY)
