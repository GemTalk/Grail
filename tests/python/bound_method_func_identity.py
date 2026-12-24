"""A bound method's ``__func__`` is the function its class holds.

``obj.meth.__func__`` is the one function object ``type(obj).meth`` answers,
whichever class in the chain defines it.  Code compares them by identity to
learn whether a subclass overrode a method: importlib.abc's SourceLoader asks
``self.path_stats.__func__ is SourceLoader.path_stats`` (and the same of
``path_mtime``) to decide whether to answer through the other one.  In Grail
the bound method of an INHERITED method answered a second function, equal to
the class's but not the same object, so every such test said "overridden",
and SourceLoader's two defaults called each other until RecursionError.

Each check answers a list of identities.  Every EXPECTED value was produced
by running this file under CPython 3.14 (``--emit``), not written by hand.
"""

import abc
import importlib.abc
import sys
import warnings


class Base:
    def meth(self):
        return 'base'


class Child(Base):
    pass


class GrandChild(Child):
    pass


class Override(Base):
    def meth(self):
        return 'override'


def inherited_method():
    child = Child()
    return [child.meth.__func__ is Base.meth,
            child.meth.__func__ is Child.meth,
            GrandChild().meth.__func__ is Base.meth,
            child.meth.__func__ is Base().meth.__func__,
            child.meth.__func__ is child.meth.__func__]


def own_method():
    base = Base()
    return [base.meth.__func__ is Base.meth,
            Override().meth.__func__ is Override.meth,
            Override().meth.__func__ is Base.meth]


def calls_through_the_function():
    child = Child()
    return [child.meth.__func__(child), Override().meth.__func__(Override())]


class AbcBase(metaclass=abc.ABCMeta):
    def hook(self):
        return 1


class AbcChild(AbcBase):
    pass


def abc_class():
    return [AbcChild().hook.__func__ is AbcBase.hook,
            AbcChild().hook.__func__ is AbcChild.hook]


def assigned_after_the_class():
    class Late:
        pass

    class LateChild(Late):
        pass

    def extra(self):
        return 'extra'

    Late.extra = extra
    child = LateChild()
    return [child.extra.__func__ is Late.extra,
            child.extra.__func__ is LateChild.extra,
            child.extra()]


class _Loader(importlib.abc.SourceLoader):
    def get_data(self, path):
        return b''

    def get_filename(self, fullname):
        return 'mod.py'


def source_loader_stat_defaults():
    loader = _Loader()
    out = [loader.path_stats.__func__ is importlib.abc.SourceLoader.path_stats,
           loader.path_mtime.__func__ is importlib.abc.SourceLoader.path_mtime]
    try:
        loader.path_stats('mod.py')
        out.append('no error')
    except OSError:
        out.append('OSError')
    with warnings.catch_warnings():
        warnings.simplefilter('ignore', DeprecationWarning)
        try:
            loader.path_mtime('mod.py')
            out.append('no error')
        except OSError:
            out.append('OSError')
    return out


def _results():
    out = {}
    checks = {
        'inherited_method': inherited_method,
        'own_method': own_method,
        'calls_through_the_function': calls_through_the_function,
        'abc_class': abc_class,
        'assigned_after_the_class': assigned_after_the_class,
        'source_loader_stat_defaults': source_loader_stat_defaults,
    }
    for name, check in checks.items():
        try:
            out[name] = check()
        except Exception as e:
            out[name] = 'raised %s: %s' % (type(e).__name__, e)
    return out


EXPECTED = {
    'inherited_method': [True, True, True, True, True],
    'own_method': [True, True, False],
    'calls_through_the_function': ['base', 'override'],
    'abc_class': [True, True],
    'assigned_after_the_class': [True, True, 'extra'],
    'source_loader_stat_defaults': [True, True, 'OSError', 'OSError'],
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
