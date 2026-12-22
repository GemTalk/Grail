# The functions a module BODY makes, and the names they answer (#2407).
#
# A def's __name__, __qualname__, __module__, __doc__ and __code__ are stamped
# when the def runs, and functools.wraps copies the wrapped function's names and
# __wrapped__ onto the wrapper.  A session that binds the deployed module does
# not run its body, so each shape below read ``<closure>'' there, with no
# __code__ and no __wrapped__, until the module's committed record carried them
# (importlib >> ___recordFunctionSlotsOf___:name:).
#
# A function held only in a container -- a dict, a list, a functools.partial
# -- is one the record's walk of globals and classes never reaches; its def
# site is recorded because the body stamped it (#2936).
#
# DeployedFunctionSlotsTestCase loads this on both codegen arms, drops this
# session's stamps for its functions -- what a later session starts without --
# and checks summary() again.  tests/scripts/runDeployedFunctionNamesTest.gs is
# the real multi-session check.  EXPECTED is CPython 3.14's answer.
import functools


def _not_a_base(name):
    def __init_subclass__(cls, *args, **kwargs):
        raise TypeError(name)
    return classmethod(__init_subclass__)


def _cache(func):
    @functools.wraps(func)
    def inner(*args, **kwds):
        return func(*args, **kwds)
    return inner


def _make():
    def made(p, q=1):
        "made doc"
        return p + q
    return made


TABLE = {'f': _make()}
HOOKS = [lambda x: x + 1]
PART = functools.partial(_make(), 10)

# The body also runs other modules' code, which makes their functions: this
# bound makes _typing's lazy-value ``evaluate``.  Its def site is _typing's,
# and stays out of this module's record (DeployedFunctionSlotsTestCase >>
# testADefSiteOfAnotherModuleIsNotRecorded).
class Lazy[T: int]:
    pass

FLAG = True


class Shapes:
    if FLAG:
        def guarded(self):
            "guarded doc"
            return 'guarded'

        @property
        def prop(self):
            return 'prop'
    else:
        def guarded(self):
            return 'other'

    __init_subclass__ = _not_a_base('Shapes')
    handlers = {'h': _make()}

    @_cache
    def __getitem__(self, key):
        "getitem doc"
        return key

    def generic[T](self, arg: T) -> T:
        return arg


if FLAG:
    def top_guarded():
        return 1


@_cache
def top_wrapped(x):
    "top doc"
    return x


def _describe(f):
    return (f.__name__, f.__qualname__, f.__module__, f.__doc__, f.__code__.co_name,
            f.__wrapped__.__qualname__ if hasattr(f, '__wrapped__') else None)


def observe():
    S = Shapes
    return {
        'guarded': _describe(S.guarded),
        'prop': _describe(S.prop.fget),
        'init_subclass': _describe(S.__dict__['__init_subclass__'].__func__),
        'init_subclass_closure': S.__dict__['__init_subclass__'].__func__.__closure__[0].cell_contents,
        'getitem': _describe(S.__getitem__),
        'generic': _describe(S.generic),
        'generic_type_params': [t.__name__ for t in S.generic.__type_params__],
        'in_dict': _describe(TABLE['f']),
        'in_list': _describe(HOOKS[0]),
        'in_partial': _describe(PART.func),
        'in_class_dict': _describe(S.handlers['h']),
        'container_defaults': (TABLE['f'].__defaults__, PART.func.__defaults__),
        'container_calls': (TABLE['f'](1), HOOKS[0](1), PART(1), S.handlers['h'](2)),
        'top_guarded': _describe(top_guarded),
        'top_wrapped': _describe(top_wrapped),
        'calls': (S()[3], S().guarded(), S().prop, top_guarded(), top_wrapped(4)),
    }


M = __name__
EXPECTED = {
    'guarded': ('guarded', 'Shapes.guarded', M, 'guarded doc', 'guarded', None),
    'prop': ('prop', 'Shapes.prop', M, None, 'prop', None),
    'init_subclass': ('__init_subclass__', '_not_a_base.<locals>.__init_subclass__', M,
                      None, '__init_subclass__', None),
    'init_subclass_closure': 'Shapes',
    'getitem': ('__getitem__', 'Shapes.__getitem__', M, 'getitem doc', 'inner',
                'Shapes.__getitem__'),
    'generic': ('generic', 'Shapes.generic', M, None, 'generic', None),
    'generic_type_params': ['T'],
    'in_dict': ('made', '_make.<locals>.made', M, 'made doc', 'made', None),
    'in_list': ('<lambda>', '<lambda>', M, None, '<lambda>', None),
    'in_partial': ('made', '_make.<locals>.made', M, 'made doc', 'made', None),
    'in_class_dict': ('made', '_make.<locals>.made', M, 'made doc', 'made', None),
    'container_defaults': ((1,), (1,)),
    'container_calls': (2, 2, 11, 3),
    'top_guarded': ('top_guarded', 'top_guarded', M, None, 'top_guarded', None),
    'top_wrapped': ('top_wrapped', 'top_wrapped', M, 'top doc', 'inner', 'top_wrapped'),
    'calls': (3, 'guarded', 'prop', 1, 4),
}


def summary():
    r = observe()
    keys = sorted(EXPECTED)
    disagreeing = sorted(k for k in keys if r.get(k, '<missing>') != EXPECTED[k])
    return '%d checks, %d disagreeing %r' % (len(keys), len(disagreeing), disagreeing)


if __name__ == '__main__':
    r = observe()
    for key in sorted(EXPECTED):
        actual = r.get(key, '<missing>')
        print('%-5s %-22s -> %r' % ('OK' if actual == EXPECTED[key] else 'FAIL', key, actual))
    print(summary())
